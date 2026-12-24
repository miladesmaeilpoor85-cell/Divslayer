"""Known duplicate pattern and strict unsigned-only failure cases."""
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path
from tools.android_release_apk_audit import manifest_elements,manifest_info
from tools.android_unsigned_provider_repair import repair_manifest,require_unsigned_apk,repair_unsigned_apk
from tools.test_android_release_apk_audit import PACKAGE,fixture_manifest


class ProviderRepair(unittest.TestCase):
    def test_exact_known_duplicate_only(self):
        b=fixture_manifest(duplicate=True,distinct_duplicate=True)
        after=repair_manifest(b,PACKAGE)
        info=manifest_info(after)
        self.assertEqual(info['providers'],{'androidx.core.content.FileProvider':PACKAGE+'.fileprovider','androidx.startup.InitializationProvider':PACKAGE+'.androidx-startup'})
        before=manifest_elements(b); expected=manifest_elements(after)
        changes=[]
        for (p,t,a),(q,u,c) in zip(before,expected):
            self.assertEqual((p,t),(q,u));
            if a!=c:changes.append((a,c))
        self.assertEqual(len(changes),1)
    def test_ambiguous_or_unfamiliar_manifest_refused(self):
        for kwargs,reason in [({},'not the proven'),({'duplicate':True},'two distinct'),({'duplicate':True,'distinct_duplicate':True,'extra_provider':True},'unexpected'),({'duplicate':True,'distinct_duplicate':True,'extra_ref':True},'additional references'),({'duplicate':True,'distinct_duplicate':True,'utf8':True},'only unstyled UTF16'),({'wrong_startup':True},'not the proven')]:
            with self.subTest(kwargs=kwargs):
                with self.assertRaisesRegex(ValueError,reason):repair_manifest(fixture_manifest(**kwargs),PACKAGE)
        with self.assertRaisesRegex(ValueError,'unexpected manifest package'):repair_manifest(fixture_manifest(duplicate=True,distinct_duplicate=True),'com.other.candidate')
        with self.assertRaises(ValueError):repair_manifest(fixture_manifest(duplicate=True,distinct_duplicate=True)[:-4],PACKAGE)
    def test_v1_signed_entry_rejected_before_output(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'signed.apk';out=Path(d)/'out.apk'
            for signature in ['META-INF/MANIFEST.MF','META-INF/KEY.SF','META-INF/KEY.RSA','META-INF/SIG-ALIAS']:
                with self.subTest(signature=signature):
                    with zipfile.ZipFile(p,'w') as z:z.writestr('AndroidManifest.xml',fixture_manifest(duplicate=True,distinct_duplicate=True));z.writestr(signature,b'signature fixture')
                    with self.assertRaisesRegex(ValueError,'v1 signature'):repair_unsigned_apk(p,out,PACKAGE,Path('unused'))
                    self.assertFalse(out.exists())
    def test_v2_block_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'signed.apk'
            with zipfile.ZipFile(p,'w') as z:z.writestr('AndroidManifest.xml',fixture_manifest(duplicate=True,distinct_duplicate=True))
            b=bytearray(p.read_bytes()); e=b.rfind(b'PK\x05\x06'); cd,=struct.unpack_from('<I',b,e+16)
            # Fake signature block footer for structural negative test only.
            tag=struct.pack('<Q',24)+struct.pack('<Q',24)+b'APK Sig Block 42'; b[cd:cd]=tag;struct.pack_into('<I',b,e+len(tag)+16,cd+len(tag));p.write_bytes(b)
            with self.assertRaisesRegex(ValueError,'v2/v3 signing block'):require_unsigned_apk(p)
    def test_non_signature_nested_manifest_allowed_and_no_overwrite(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'unsigned.apk'; out=Path(d)/'out.apk'
            with zipfile.ZipFile(p,'w') as z:z.writestr('AndroidManifest.xml',fixture_manifest(duplicate=True,distinct_duplicate=True));z.writestr('META-INF/versions/9/OSGI-INF/MANIFEST.MF',b'library metadata')
            require_unsigned_apk(p);out.write_bytes(b'existing')
            with self.assertRaisesRegex(ValueError,'new private file'):repair_unsigned_apk(p,out,PACKAGE,Path('unused'))
            self.assertEqual(out.read_bytes(),b'existing')

if __name__=='__main__':unittest.main()
