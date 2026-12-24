"""Fail-closed, read-only validation for a Divslayer release APK. No keys or signing.

APK-only: AAB requires separate bundletool validation. Structural ELF/ZIP checks
never claim actual execution on a 16 KiB Android device.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess
import sys
import zipfile

ANDROID = 'http://schemas.android.com/apk/res/android'
NONE = 0xffffffff
ABI = {'arm64-v8a': (2, 183, 16384), 'armeabi-v7a': (1, 40, 4096)}
BUILTIN_DENY = {'tests', 'docs', 'tools', 'ci', '.github', 'art_source', 'creative', 'experiments'}
REQUIRED = {'assets/data/Maps/village.json', 'assets/data/audio_credits.json',
            'assets/scenes/main.tscn.remap', 'assets/scripts/main.gdc', 'assets/project.binary'}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unpack(fmt, data, offset):
    require(0 <= offset <= len(data) - struct.calcsize(fmt), 'truncated binary structure')
    return struct.unpack_from(fmt, data, offset)


def chunk(data, offset):
    t, h, n = unpack('<HHI', data, offset)
    require(h >= 8 and n >= h and offset + n <= len(data) and n % 4 == 0, 'invalid AXML chunk size')
    return t, h, n


def string_pool(data, offset, h, size):
    require(h >= 28, 'short AXML string pool')
    count, style_count, flags, start, styles = unpack('<IIIII', data, offset + 8)
    require(h + 4*(count + style_count) <= start <= size, 'invalid string pool offsets')
    end = offset + (styles if styles else size)
    require(offset + start <= end <= offset + size, 'invalid string pool boundary')
    results = []
    def length8(p):
        require(p < end, 'truncated UTF-8 length')
        x = data[p]; p += 1
        if x & 128:
            require(p < end, 'truncated UTF-8 length')
            x = ((x & 127) << 8) | data[p]; p += 1
        return x, p
    for i in range(count):
        rel, = unpack('<I', data, offset + h + i*4)
        p = offset + start + rel
        require(p < end, 'string offset outside pool')
        if flags & 0x100:
            chars, p = length8(p); length, p = length8(p)
            require(p + length < end and data[p+length] == 0, 'invalid UTF-8 terminator')
            value = data[p:p+length].decode('utf-8'); require(len(value.encode('utf-16le'))//2 == chars, 'UTF-8 length mismatch')
        else:
            length, = unpack('<H', data, p); p += 2
            if length & 0x8000:
                low, = unpack('<H', data, p); p += 2; length = ((length & 0x7fff) << 16) | low
            require(p + 2*length + 2 <= end and data[p+2*length:p+2*length+2] == b'\0\0', 'invalid UTF-16 terminator')
            value = data[p:p+2*length].decode('utf-16le')
        results.append(value)
    return results


def manifest_elements(data):
    t, h, length = chunk(data, 0)
    require(t == 3 and h == 8 and length == len(data), 'not a complete Android binary XML manifest')
    strings = None; stack = []; elems = []; offset = h
    def st(i):
        if i == NONE: return None
        require(strings is not None and i < len(strings), 'invalid AXML string reference')
        return strings[i]
    while offset < length:
        typ, header, size = chunk(data, offset)
        if typ == 1:
            require(strings is None and not stack, 'duplicate string pool'); strings = string_pool(data, offset, header, size)
        elif typ == 0x102:
            require(strings is not None and header >= 16 and size >= header+20, 'short or uninitialized XML start element')
            ns, name, start, width, count, *_ = unpack('<II6H', data, offset+header)
            require(start >= 20 and width == 20 and header+start+count*width <= size, 'bad XML attribute bounds')
            tag = (st(ns), st(name)); attrs = {}
            for i in range(count):
                ans, aname, raw, vsize, reserved, vtype, value = unpack('<IIIHBBI', data, offset+header+start+i*width)
                require(vsize == 8 and reserved == 0, 'unsupported Android typed value')
                key=(st(ans),st(aname)); require(key not in attrs, 'duplicate XML attribute')
                if vtype == 3:
                    v=st(value); require(v is not None and (raw == NONE or st(raw) == v), 'raw and typed manifest strings disagree')
                elif vtype in (0x10,0x11): v=value
                elif vtype == 0x12: v=bool(value)
                else: v=('typed',vtype,value)
                attrs[key]=v
            elems.append((tuple(s[1] for s in stack),tag,attrs)); stack.append(tag)
        elif typ == 0x103:
            require(header >= 16 and size >= header+8, 'short XML end element')
            ns,name=unpack('<II',data,offset+header); require(stack and stack.pop()==(st(ns),st(name)), 'invalid XML nesting')
        elif typ not in (0x100,0x101,0x104,0x180):
            raise ValueError(f'unknown AXML chunk {typ:#x}')
        offset += size
    require(not stack and strings is not None and elems and elems[0][1] == (None,'manifest'), 'invalid manifest root')
    return elems


def manifest_info(data):
    elems=manifest_elements(data)
    def single(tag,parent):
        items=[a for p,t,a in elems if p==parent and t==(None,tag)]
        require(len(items)==1,f'expected exactly one {tag}'); return items[0]
    root=single('manifest',()); sdk=single('uses-sdk',('manifest',)); app=single('application',('manifest',))
    def a(attrs,n): return attrs.get((ANDROID,n))
    prov={}; seen=set()
    for parents,tag,attrs in elems:
        if parents==('manifest','application') and tag==(None,'provider'):
            name=a(attrs,'name'); auth=a(attrs,'authorities')
            require(isinstance(name,str) and name and name not in prov, 'missing or duplicate provider name')
            require(isinstance(auth,str) and auth, f'missing/literal provider authorities: {name}')
            parts=auth.split(';')
            require(all(re.fullmatch(r'[A-Za-z0-9_.-]+',x) for x in parts), f'invalid provider authorities: {auth}')
            require(not (set(parts)&seen) and len(parts)==len(set(parts)),f'duplicate provider authority: {auth}')
            seen.update(parts); prov[name]=auth
    permissions=[]
    for parents,tag,attrs in elems:
        if parents==('manifest',) and tag[1] and tag[1].startswith('uses-permission'):
            p=a(attrs,'name'); require(isinstance(p,str) and p, 'invalid uses-permission'); permissions.append(p)
    # Startup and FileProvider must remain separate exactly as the official template intends.
    package=root.get((None,'package'))
    require(isinstance(package,str) and package,'missing manifest package')
    require(prov.get('androidx.core.content.FileProvider')==package+'.fileprovider','unexpected FileProvider authority')
    require(prov.get('androidx.startup.InitializationProvider')==package+'.androidx-startup','unexpected InitializationProvider authority')
    launcher=False
    for i,(parents,tag,attrs) in enumerate(elems):
        if parents!=('manifest','application') or tag[1] not in ('activity','activity-alias'): continue
        if a(attrs,'exported') is not True: continue
        base=parents+(tag[1],); actions=set(); categories=set()
        for p,t,v in elems[i+1:]:
            if len(p)<len(base) or p[:len(base)]!=base: break
            if p==base and t[1]=='intent-filter':
                launcher |= 'android.intent.action.MAIN' in actions and 'android.intent.category.LAUNCHER' in categories
                actions=set(); categories=set()
            elif p==base+('intent-filter',) and t[1]=='action': actions.add(a(v,'name'))
            elif p==base+('intent-filter',) and t[1]=='category': categories.add(a(v,'name'))
        launcher |= 'android.intent.action.MAIN' in actions and 'android.intent.category.LAUNCHER' in categories
    return {'package':package,'version_code':a(root,'versionCode'),'version_name':a(root,'versionName'),
            'min_sdk':a(sdk,'minSdkVersion'),'target_sdk':a(sdk,'targetSdkVersion'),
            'debuggable':a(app,'debuggable'),'extract_native_libs':a(app,'extractNativeLibs'),
            'providers':prov,'permissions':sorted(set(permissions)),'launcher':launcher}


def elf_load_alignment(data, abi):
    cls,machine,page=ABI[abi]
    require(len(data)>=64 and data[:4]==b'\x7fELF' and data[4:6]==bytes((cls,1)),f'{abi}: invalid ELF class/endianness')
    actual,=unpack('<H',data,18); require(actual==machine,f'{abi}: wrong ELF machine {actual}')
    if cls==2:
        phoff,=unpack('<Q',data,32); width,count=unpack('<HH',data,54); fmt='<IIQQQQQQ'; off_i,va_i,size_i=2,3,5
    else:
        phoff,=unpack('<I',data,28); width,count=unpack('<HH',data,42); fmt='<IIIIIIII'; off_i,va_i,size_i=1,2,4
    require(width==struct.calcsize(fmt) and count>0 and phoff+width*count<=len(data),'invalid ELF program headers')
    loads=[]
    for i in range(count):
        row=unpack(fmt,data,phoff+i*width)
        if row[0]!=1: continue
        off,virt,fsz,align=row[off_i],row[va_i],row[size_i],row[-1]
        require(align>=page and align&(align-1)==0 and off%page==virt%page and off+fsz<=len(data),f'{abi}: invalid PT_LOAD alignment/offset {align:#x}')
        loads.append(align)
    require(loads,f'{abi}: no loadable ELF segments'); return loads


def apk_audit(path, *, package, version_code, version_name, abis, min_sdk=24,target_sdk=36, max_bytes=150_000_000, allow_permissions=()):
    path=Path(path); size=path.stat().st_size
    require(0<size<=max_bytes,f'APK exceeds size limit: {size}/{max_bytes}')
    require(abis and set(abis)<=ABI.keys(),'unexpected ABI policy')
    with zipfile.ZipFile(path) as z, path.open('rb') as raw:
        names=z.namelist(); require(len(names)==len(set(names)), 'duplicate ZIP entry')
        require(z.testzip() is None,'ZIP CRC failure')
        require(REQUIRED<=set(names),f'missing game runtime entries: {sorted(REQUIRED-set(names))}')
        for n in names:
            p=PurePosixPath(n); require(not p.is_absolute() and '..' not in p.parts and '\\' not in n,'unsafe archive name')
            if len(p.parts)>1 and p.parts[0]=='assets':
                require(not p.parts[1].startswith('PROVENANCE_REGISTER.'),f'development provenance metadata in APK: {n}')
                require(not (len(p.parts)>2 and p.parts[1] in {'scripts','scenes'} and p.parts[2]=='dev'),f'development review resource in APK: {n}')
                require(not (p.parts[1]=='.godot' and re.search(r'-(?:mage_cast_runtime_qa|warrior_animation_review)\.scn$',p.name)),f'development review cache resource in APK: {n}')
                require(p.parts[1] not in BUILTIN_DENY and not (len(p.parts)>2 and p.parts[1]=='addons' and p.parts[2].lower() in {'gut','gdunit4'}),f'development resource in APK: {n}')
                require(p.suffix.lower() not in {'.py','.patch','.zip','.gd'},f'raw development source in APK: {n}')
        info=manifest_info(z.read('AndroidManifest.xml'))
        require((info['package'],info['version_code'],info['version_name'],info['min_sdk'],info['target_sdk'])==(package,version_code,version_name,min_sdk,target_sdk),f'manifest identity/SDK mismatch: {info}')
        require(info['debuggable'] in (None,False),'debuggable release APK')
        require(info['launcher'],'missing exported MAIN/LAUNCHER activity')
        require(set(info['permissions'])<=set(allow_permissions),f'unapproved requested permissions: {info["permissions"]}')
        native=[n for n in names if n.startswith('lib/') and n.endswith('.so')]
        actual={n.split('/')[1] for n in native}; require(actual==set(abis),f'APK ABI mismatch {sorted(actual)}')
        for abi in abis:
            for name in ('libc++_shared.so','libgodot_android.so'):
                require(f'lib/{abi}/{name}' in native,f'missing {abi}/{name}')
        alignments={}
        for n in native:
            abi=n.split('/')[1]; entry=z.getinfo(n); alignments[n]=elf_load_alignment(z.read(n),abi)
            require(entry.compress_type in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED),f'unknown native compression: {n}')
            if entry.compress_type==zipfile.ZIP_STORED:
                raw.seek(entry.header_offset); local=raw.read(30); require(local[:4]==b'PK\x03\x04','invalid ZIP local header'); fn,extra=unpack('<HH',local,26)
                required=ABI[abi][2]; require((entry.header_offset+30+fn+extra)%required==0,f'unaligned stored native file {n}')
            else: require(info['extract_native_libs'] is True,f'compressed native lib without extraction: {n}')
    with path.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
    return {'ok':True,'size':size,'sha256':digest,'manifest':info,'native_pt_load_alignments':alignments,'zip_entries':len(names)}


def verify_zipalign(path, executable):
    # Official modern Build Tools syntax; older packages must fail, not silently relax 16KB checks.
    subprocess.run([str(executable),'-c','-P','16','4',str(path)],check=True,timeout=120)


def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('apk',type=Path); p.add_argument('--package',required=True); p.add_argument('--version-code',required=True,type=int); p.add_argument('--version-name',required=True); p.add_argument('--abi',choices=sorted(ABI),action='append',required=True); p.add_argument('--zipalign',type=Path,required=True); p.add_argument('--max-bytes',type=int,default=150_000_000); p.add_argument('--allow-permission',action='append',default=[],choices=['android.permission.VIBRATE']); args=p.parse_args(argv)
    try:
        report=apk_audit(args.apk,package=args.package,version_code=args.version_code,version_name=args.version_name,abis=args.abi,max_bytes=args.max_bytes,allow_permissions=args.allow_permission); verify_zipalign(args.apk,args.zipalign); print(json.dumps(report,indent=2,ensure_ascii=False)); return 0
    except (OSError,ValueError,UnicodeError,struct.error,KeyError,zipfile.BadZipFile,subprocess.SubprocessError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)},ensure_ascii=False),file=sys.stderr); return 1

if __name__=='__main__': raise SystemExit(main())
