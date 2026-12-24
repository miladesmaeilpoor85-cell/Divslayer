"""Synthetic binary fixtures exercise parser/validator failure modes without building/signing APKs."""
import struct as s
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import subprocess
import zipfile
from tools.android_release_apk_audit import (ANDROID,NONE,REQUIRED,apk_audit,manifest_info,elf_load_alignment,verify_zipalign)

PACKAGE='com.divslayer.release.candidate'


def fixture_manifest(duplicate=False, debug=False, permission=None, sdk=36, split_filters=False, utf8=False, wrong_startup=False,distinct_duplicate=False,extra_provider=False,extra_ref=False):
    strs=[]; nodes=[]
    def idx(x):
        if x is None:return NONE
        if x not in strs:strs.append(x)
        return strs.index(x)
    def start(tag, attrs={}, force_auth_duplicate=False):
        ti=idx(tag); packed=[]
        for (ns,n),v in attrs.items():
            ni=idx(ns); vi=idx(n)
            if isinstance(v,str):
                raw=idx(v);dtype=3
                if force_auth_duplicate and n=='authorities':raw=len(strs);strs.append(v)
                d=raw
            elif isinstance(v,bool):raw=NONE;dtype=0x12;d=int(v)
            else:raw=NONE;dtype=0x10;d=v
            packed.append(s.pack('<IIIHBBI',ni,vi,raw,8,0,dtype,d))
        ab=b''.join(packed); nodes.append(s.pack('<HHIII',0x102,16,36+len(ab),1,NONE)+s.pack('<II6H',NONE,ti,20,20,len(packed),0,0,0)+ab)
    def end(tag):nodes.append(s.pack('<HHIIIII',0x103,16,24,1,NONE,NONE,idx(tag)))
    def a(**kwargs):return {(ANDROID,k):v for k,v in kwargs.items()}
    start('manifest',{(None,'package'):PACKAGE,**a(versionCode=12,versionName='1.0.0-candidate')})
    start('uses-sdk',a(minSdkVersion=24,targetSdkVersion=sdk));end('uses-sdk')
    if permission:start('uses-permission',a(name=permission));end('uses-permission')
    start('application',a(debuggable=debug,extractNativeLibs=True,**({'label':PACKAGE+'.fileprovider'} if extra_ref else {})))
    start('provider',a(name='androidx.core.content.FileProvider',authorities=PACKAGE+'.fileprovider',exported=False));end('provider')
    start('provider',a(name='androidx.startup.InitializationProvider',exported=False,authorities=PACKAGE+('.fileprovider' if duplicate else '.wrong' if wrong_startup else '.androidx-startup')),force_auth_duplicate=distinct_duplicate);end('provider')
    if extra_provider:start('provider',a(name='unexpected.Provider',authorities=PACKAGE+'.unexpected'));end('provider')
    start('activity-alias',a(exported=True));start('intent-filter');start('action',a(name='android.intent.action.MAIN'));end('action')
    if split_filters:end('intent-filter');start('intent-filter')
    start('category',a(name='android.intent.category.LAUNCHER'));end('category');end('intent-filter');end('activity-alias');end('application');end('manifest')
    pool=b''; offsets=[]
    for x in strs:
        offsets.append(len(pool)); raw=x.encode('utf-8' if utf8 else 'utf-16le')
        pool+=(bytes((len(x),len(raw)))+raw+b'\0') if utf8 else s.pack('<H',len(x))+raw+b'\0\0'
    pool+=b'\0'*(-len(pool)%4); startat=28+4*len(strs)
    sp=s.pack('<HHIIIIII',1,28,startat+len(pool),len(strs),0,0x100 if utf8 else 0,startat,0)+s.pack('<'+'I'*len(offsets),*offsets)+pool
    body=sp+b''.join(nodes);return s.pack('<HHI',3,8,len(body)+8)+body


def elf(abi='arm64-v8a',align=None):
    is64=abi=='arm64-v8a'; b=bytearray(256);b[:6]=b'\x7fELF'+bytes((2 if is64 else 1,1));s.pack_into('<H',b,18,183 if is64 else 40)
    if is64:s.pack_into('<Q',b,32,64);s.pack_into('<HH',b,54,56,1);s.pack_into('<IIQQQQQQ',b,64,1,5,0,0,0,128,128,align or 16384)
    else:s.pack_into('<I',b,28,64);s.pack_into('<HH',b,42,32,1);s.pack_into('<IIIIIIII',b,64,1,0,0,0,128,128,5,align or 4096)
    return bytes(b)


class ReleaseAudit(unittest.TestCase):
    def test_valid_manifest_both_encoding(self):
        for utf8 in (False,True):
            with self.subTest(utf8=utf8):
                x=manifest_info(fixture_manifest(utf8=utf8));self.assertTrue(x['launcher']);self.assertEqual(x['providers']['androidx.startup.InitializationProvider'],PACKAGE+'.androidx-startup');self.assertEqual(x['target_sdk'],36)
    def test_duplicate_provider_real_regression(self):
        with self.assertRaisesRegex(ValueError,'duplicate provider authority'):manifest_info(fixture_manifest(duplicate=True))
    def test_wrong_unique_startup_rejected(self):
        with self.assertRaisesRegex(ValueError,'unexpected InitializationProvider'):manifest_info(fixture_manifest(wrong_startup=True))
    def test_malformed_and_filter_ambiguity(self):
        with self.assertRaises(ValueError):manifest_info(fixture_manifest()[:-4])
        self.assertFalse(manifest_info(fixture_manifest(split_filters=True))['launcher'])
    def test_elf_align_abi(self):
        self.assertEqual(elf_load_alignment(elf(),'arm64-v8a'),[16384]);self.assertEqual(elf_load_alignment(elf('armeabi-v7a'),'armeabi-v7a'),[4096])
        with self.assertRaisesRegex(ValueError,'alignment/offset'):elf_load_alignment(elf(align=4096),'arm64-v8a')
        with self.assertRaisesRegex(ValueError,'ELF class'):elf_load_alignment(elf('armeabi-v7a'),'arm64-v8a')
    def apk(self,p,manifest=None,leak=None,abi='arm64-v8a',bad_elf=False,omit=None):
        with zipfile.ZipFile(p,'w',compression=zipfile.ZIP_DEFLATED) as z:
            z.writestr('AndroidManifest.xml',manifest or fixture_manifest())
            for path in REQUIRED:
                if path!=omit:z.writestr(path,b'fixture')
            for lib in ('libc++_shared.so','libgodot_android.so'):z.writestr(f'lib/{abi}/{lib}',elf(abi,4096 if bad_elf else None))
            if leak:z.writestr(leak,b'unwanted')
    def validate(self,p,**kwargs):
        return apk_audit(p,package=PACKAGE,version_code=12,version_name='1.0.0-candidate',abis=['arm64-v8a'],**kwargs)
    def test_archive_actual_negatives(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'fixture.apk';self.apk(p);self.assertTrue(self.validate(p)['ok'])
            cases=[({'manifest':fixture_manifest(duplicate=True)},'duplicate provider'),({'manifest':fixture_manifest(debug=True)},'debuggable'),({'manifest':fixture_manifest(permission='android.permission.INTERNET')},'permissions'),({'manifest':fixture_manifest(sdk=33)},'mismatch'),({'manifest':fixture_manifest(split_filters=True)},'LAUNCHER'),({'leak':'assets/tests/foo.gdc'},'development resource'),({'leak':'assets/PROVENANCE_REGISTER.csv.import'},'development provenance metadata'),({'leak':'assets/PROVENANCE_REGISTER.author.translation'},'development provenance metadata'),({'leak':'assets/scripts/dev/warrior_animation_review.gdc'},'development review resource'),({'leak':'assets/scenes/dev/mage_cast_runtime_qa.tscn.remap'},'development review resource'),({'leak':'assets/.godot/exported/123/export-abc-mage_cast_runtime_qa.scn'},'development review cache resource'),({'leak':'assets/addons/gut/test.gdc'},'development resource'),({'omit':'assets/data/Maps/village.json'},'runtime entries'),({'abi':'armeabi-v7a'},'ABI mismatch'),({'bad_elf':True},'alignment/offset')]
            for kwargs,reason in cases:
                with self.subTest(reason=reason):
                    self.apk(p,**kwargs)
                    with self.assertRaisesRegex(ValueError,reason):self.validate(p)
            self.apk(p)
            with self.assertRaisesRegex(ValueError,'size limit'):self.validate(p,max_bytes=1)
    def test_zipalign_requires_modern_mode_and_success(self):
        with patch('tools.android_release_apk_audit.subprocess.run') as run:
            verify_zipalign(Path('x.apk'),Path('/tools/zipalign'));run.assert_called_once_with(['/tools/zipalign','-c','-P','16','4','x.apk'],check=True,timeout=120)
            run.side_effect=subprocess.CalledProcessError(1,'zipalign')
            with self.assertRaises(subprocess.CalledProcessError):verify_zipalign(Path('x.apk'),Path('/tools/zipalign'))

if __name__=='__main__':unittest.main()
