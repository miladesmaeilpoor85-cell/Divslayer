"""Repair the proven Godot AndroidX authority export defect BEFORE signing only.

This is not a generic manifest editor. It refuses already-signed APKs, unfamiliar
manifest layouts, ambiguous references, extra providers, and any package/content
change outside the single known InitializationProvider string.
"""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import zipfile

if __package__:
    from .android_release_apk_audit import ANDROID, NONE, chunk, manifest_elements, manifest_info, require, string_pool, unpack
else:
    from android_release_apk_audit import ANDROID, NONE, chunk, manifest_elements, manifest_info, require, string_pool, unpack

FILE = 'androidx.core.content.FileProvider'
STARTUP = 'androidx.startup.InitializationProvider'


def require_unsigned_apk(path):
    with zipfile.ZipFile(path) as z, Path(path).open('rb') as raw:
        names=z.namelist(); require(len(names)==len(set(names)), 'duplicate APK entries')
        signatures=[n for n in names if re.fullmatch(r'META-INF/(?:MANIFEST\.MF|SIG-[^/]+|[^/]+\.(?:SF|RSA|DSA|EC))',n,re.I)]
        require(not signatures,f'APK contains v1 signature metadata: {signatures}')
        # APK Signature Schemes v2/v3 use a Signing Block immediately before
        # the ZIP central directory. Its 16-byte magic is part of the block.
        require(z.start_dir>=24,'invalid APK central directory offset')
        raw.seek(z.start_dir-16); magic=raw.read(16)
        require(magic!=b'APK Sig Block 42','APK contains v2/v3 signing block')
        raw.seek(z.start_dir); require(raw.read(4)==b'PK\x01\x02','invalid APK central directory')


def repair_manifest(data, package):
    require(isinstance(package,str) and re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+',package),'invalid expected package')
    before=manifest_elements(data)
    root=before[0]; require(root[1]==(None,'manifest') and root[2].get((None,'package'))==package,'unexpected manifest package')
    old=package+'.fileprovider'; new=package+'.androidx-startup'
    expected={FILE,STARTUP}; providers={}
    for parents,tag,attrs in before:
        if tag==(None,'provider'):
            require(parents==('manifest','application'),'provider in unexpected location')
            name=attrs.get((ANDROID,'name'))
            require(name in expected and name not in providers,'unexpected or duplicate provider')
            require(attrs.get((ANDROID,'authorities'))==old and attrs.get((ANDROID,'exported')) is False,'not the proven duplicate-authority pattern')
            providers[name]=attrs
    require(set(providers)==expected,'expected exactly the two known providers')
    typ,h,length=chunk(data,0); require((typ,h,length)==(3,8,len(data)),'invalid outer AXML')
    typ,h,sz=chunk(data,8); require((typ,h)==(1,28),'unsupported AXML string pool header')
    n,styles,flags,start,style_start=unpack('<IIIII',data,16)
    require(styles==flags==style_start==0 and start==h+4*n,'only unstyled UTF16 string pool supported')
    offsets=list(unpack('<'+'I'*n,data,8+h)); strings=string_pool(data,8,h,sz)
    require(len(set(offsets))==n and offsets==sorted(offsets),'aliased or unordered original string offsets')
    duplicates={i for i,v in enumerate(strings) if v==old}
    require(len(duplicates)==2 and new not in strings,'expected two distinct duplicate string pool records')
    pool=data[8+start:8+sz]; pos=8+sz; provider_indexes={}; refs={i:[] for i in duplicates}
    def ref(i,where):
        if i in refs: refs[i].append(where)
    def st(i):
        require(i<n,'invalid XML string index'); return strings[i]
    while pos<len(data):
        t,header,size=chunk(data,pos)
        if t==0x180:
            require(header==8 and (size-header)//4<=min(duplicates),'provider string unexpectedly mapped to resource ID')
        elif t in (0x100,0x101,0x103):
            require(header==16 and size==24,'unsupported namespace/end chunk')
            ref(unpack('<I',data,pos+12)[0],(pos+12,'comment'))
            for k,i in enumerate(unpack('<II',data,pos+header)):ref(i,(pos+header+4*k,'node'))
        elif t==0x104:
            # This exporter does not emit text nodes in the manifest. Refuse
            # rather than assume the target string is not referenced there.
            raise ValueError('unsupported XML text node')
        elif t==0x102:
            require(header==16,'unexpected start element header')
            ns,name,astart,asz,count,*_=unpack('<II6H',data,pos+header)
            require(astart==20 and asz==20 and header+astart+count*asz==size,'unexpected attribute layout')
            ref(unpack('<I',data,pos+12)[0],(pos+12,'comment'));ref(ns,(pos+header,'namespace'));ref(name,(pos+header+4,'element'))
            attrs={}
            for i in range(count):
                p=pos+header+astart+i*asz
                ans,an,raw,vsize,res,vtype,val=unpack('<IIIHBBI',data,p)
                ref(ans,(p,'attribute namespace'));ref(an,(p+4,'attribute name'));ref(raw,(p+8,'raw'))
                if vtype==3:
                    ref(val,(p+16,'typed string'))
                    if ans!=NONE and st(ans)==ANDROID: attrs[st(an)]=(p,raw,val)
            if st(name)=='provider':
                require('name' in attrs and 'authorities' in attrs,'provider lacks typed string attributes')
                pname=st(attrs['name'][2]); require(pname in expected and pname not in provider_indexes,'unexpected provider')
                p,raw,val=attrs['authorities'];require(raw==val and val in duplicates,'provider raw and typed indexes must share the expected record')
                provider_indexes[pname]=(p,val)
        else: raise ValueError(f'unsupported XML chunk {t:#x}')
        pos+=size
    require(pos==len(data) and set(provider_indexes)==expected,'incomplete XML scan')
    pi,ii=provider_indexes[STARTUP]; pf,fi=provider_indexes[FILE]
    require(ii!=fi and {ii,fi}==duplicates,'provider string records shared or ambiguous')
    require(refs[ii]==[(pi+8,'raw'),(pi+16,'typed string')] and refs[fi]==[(pf+8,'raw'),(pf+16,'typed string')],'provider string record has additional references')
    # Validate that every original UTF16 record is contiguous (except zero
    # alignment padding), then replace only the single proven string record.
    raw_strings=[]; last=0
    for i,off in enumerate(offsets):
        require(off==last,'unexpected UTF16 record layout'); v=strings[i].encode('utf-16le'); end=off+4+len(v)
        require(pool[off:end]==struct.pack('<H',len(v)//2)+v+b'\0\0','unexpected UTF16 record encoding')
        raw_strings.append(pool[off:end]); last=end
    padding=len(pool)-last
    require(padding<8 and not any(pool[last:]),'unexpected string pool padding')
    extra_padding=padding-(-last%4)
    require(extra_padding in (0,4),'unexpected UTF16 padding alignment')
    v=new.encode('utf-16le');raw_strings[ii]=struct.pack('<H',len(v)//2)+v+b'\0\0'
    newpool=b''; newoffsets=[]
    for record in raw_strings:newoffsets.append(len(newpool));newpool+=record
    newpool+=b'\0'*((-len(newpool)%4)+extra_padding)
    newsz=start+len(newpool)
    newchunk=struct.pack('<HHIIIIII',1,h,newsz,n,0,0,start,0)+struct.pack('<'+'I'*n,*newoffsets)+newpool
    suffix=data[8+sz:]; repaired=struct.pack('<HHI',3,8,8+len(newchunk)+len(suffix))+newchunk+suffix
    require(repaired[8+newsz:]==suffix,'non-string XML bytes changed')
    after_strings=string_pool(repaired,8,h,newsz)
    require(after_strings==[new if i==ii else text for i,text in enumerate(strings)],'another manifest string changed')
    after=manifest_elements(repaired); desired=copy.deepcopy(before)
    for parents,tag,attrs in desired:
        if tag==(None,'provider') and attrs.get((ANDROID,'name'))==STARTUP:attrs[(ANDROID,'authorities')]=new
    require(after==desired,'another manifest attribute or node changed');manifest_info(repaired)
    return repaired


def require_same_entries(before,after,manifest):
    with zipfile.ZipFile(before) as a,zipfile.ZipFile(after) as b:
        require(a.namelist()==b.namelist(),'APK entry order or names changed')
        require(b.testzip() is None,'repaired APK CRC failure')
        for n in a.namelist():
            require(a.getinfo(n).compress_type==b.getinfo(n).compress_type,f'compression changed: {n}')
            expected=manifest if n=='AndroidManifest.xml' else a.read(n)
            require(hashlib.sha256(expected).digest()==hashlib.sha256(b.read(n)).digest(),f'unexpected APK entry change: {n}')
        return len(a.namelist())


def repair_unsigned_apk(src,dst,package,zipalign):
    src=Path(src); dst=Path(dst); require(src.resolve()!=dst.resolve() and not dst.exists(),'output must be a new private file')
    require_unsigned_apk(src)  # check before any output
    with tempfile.TemporaryDirectory(prefix='.provider-repair-',dir=dst.parent) as tmp:
        repack=Path(tmp)/'repack.apk'; aligned=Path(tmp)/'aligned.apk'
        with zipfile.ZipFile(src) as orig:
            require(orig.testzip() is None,'original APK CRC failure'); manifest=repair_manifest(orig.read('AndroidManifest.xml'),package)
            with zipfile.ZipFile(repack,'w',allowZip64=True) as out:
                out.comment=orig.comment
                for item in orig.infolist():out.writestr(copy.copy(item),manifest if item.filename=='AndroidManifest.xml' else orig.read(item))
        subprocess.run([str(zipalign),'-f','-P','16','4',str(repack),str(aligned)],check=True,timeout=240)
        subprocess.run([str(zipalign),'-c','-P','16','4',str(aligned)],check=True,timeout=120)
        require_unsigned_apk(aligned); count=require_same_entries(src,aligned,manifest)
        # Atomic no-overwrite publication to the caller's PRIVATE local path.
        os.link(aligned,dst)
    with dst.open('rb') as inp:digest=hashlib.file_digest(inp,'sha256').hexdigest()
    return {'ok':True,'sha256':digest,'bytes':dst.stat().st_size,'entry_count':count,'unchanged_entries':count-1,'changed':['AndroidManifest.xml'],'signature':'unsigned; do not install or upload'}


def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('input',type=Path);p.add_argument('output',type=Path);p.add_argument('--package',required=True);p.add_argument('--zipalign',type=Path,required=True);a=p.parse_args(argv)
    try:print(json.dumps(repair_unsigned_apk(a.input,a.output,a.package,a.zipalign),indent=2));return 0
    except (OSError,ValueError,UnicodeError,struct.error,KeyError,zipfile.BadZipFile,subprocess.SubprocessError) as e:print(json.dumps({'ok':False,'error':str(e)}));return 1

if __name__=='__main__':raise SystemExit(main())
