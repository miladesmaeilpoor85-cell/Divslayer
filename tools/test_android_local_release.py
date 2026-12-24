"""Synthetic/mocked tests only; never create/read a real signing key or sign APKs."""
import argparse
import configparser
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch, Mock
import zipfile
from tools import android_local_release as L

PKG='ir.examplegame.fantasy'  # synthetic local test identity only
CERT='a'*64
TREE='b'*40

class LocalReleaseTests(unittest.TestCase):
    def test_identity_negative_matrix(self):
        self.assertEqual(L.identity(PKG,'1.2.3',42,41,40),{'arm64-v8a':42,'armeabi-v7a':41})
        for p,v,c64,c7,prev in [('com.example.divslayer.qa','1.0.0',12,11,0),('com.divslayer.release.candidate','1.0.0',12,11,0),('com.godot.game','1.0.0',12,11,0),(PKG,'1.0.0-qa',12,11,0),(PKG,'0.0.0',12,11,0),(PKG,'1.0.0',11,12,0),(PKG,'1.0.0',12,11,11),(PKG,'1.0.0',2100000001,12,0)]:
            with self.subTest(p=p,v=v,c64=c64,c7=c7,prev=prev):
                with self.assertRaises(ValueError):L.identity(p,v,c64,c7,prev)
    def test_local_only_and_private_dir(self):
        with patch.dict(L.os.environ,{'GITHUB_ACTIONS':'true'},clear=True):
            with self.assertRaisesRegex(ValueError,'automated'):L.local_only(True)
        with self.assertRaises(ValueError):L.local_only(False)
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); private=root/'private';repo=root/'repo';repo.mkdir()
            self.assertEqual(L.private_directory(private,new=True,outside=repo),private.resolve())
            with self.assertRaises(ValueError):L.private_directory(repo/'output',new=True,outside=repo)
            private.chmod(0o755)
            with self.assertRaisesRegex(ValueError,'permissions'):L.private_directory(private)
    def test_reproducible_preset_unsigned_only(self):
        template=Path(__file__).resolve().parents[1]/'ci/android-release-unsigned-split-presets.cfg'
        with tempfile.TemporaryDirectory() as d:
            out=Path(d)/'preset.cfg';L.create_unsigned_presets(template,out,PKG,'1.2.3',{'arm64-v8a':42,'armeabi-v7a':41})
            p=configparser.ConfigParser();p.read(out)
            for i,abi in enumerate(L.ABIS):
                opt=p[f'preset.{i}.options'];self.assertEqual(opt['package/signed'],'false');self.assertEqual(opt['package/unique_name'],json.dumps(PKG));self.assertEqual(opt['version/code'],str(42-i));self.assertEqual(opt['architectures/'+abi],'true');self.assertEqual(opt['keystore/release'],'""')
            tampered=Path(d)/'tampered.cfg';tampered.write_text(template.read_text().replace('package/signed=false','package/signed=true'))
            with self.assertRaisesRegex(ValueError,'unsigned template invariant'):L.create_unsigned_presets(tampered,Path(d)/'bad.cfg',PKG,'1.2.3',{'arm64-v8a':42,'armeabi-v7a':41})
    def test_already_valid_vs_proven_duplicate_only(self):
        with tempfile.TemporaryDirectory() as d:
            raw=Path(d)/'raw.apk';ready=Path(d)/'ready.apk'
            with zipfile.ZipFile(raw,'w') as z:z.writestr('AndroidManifest.xml',b'synthetic')
            args=(raw,ready,PKG,'1.2.3',42,'arm64-v8a',Path('/not-real/zipalign'))
            with patch.object(L,'require_unsigned_apk'),patch.object(L,'manifest_info',return_value={}),patch.object(L,'repair_unsigned_apk') as repair,patch.object(L,'apk_audit',return_value={'ok':True}),patch.object(L,'verify_zipalign'):
                self.assertEqual(L.validate_unsigned(*args),{'ok':True});repair.assert_not_called();self.assertEqual(raw.read_bytes(),ready.read_bytes())
            ready.unlink()
            with patch.object(L,'require_unsigned_apk'),patch.object(L,'manifest_info',side_effect=ValueError('duplicate provider authority: fixture')),patch.object(L,'repair_unsigned_apk') as repair,patch.object(L,'apk_audit',return_value={'ok':True}),patch.object(L,'verify_zipalign'):
                L.validate_unsigned(*args);repair.assert_called_once_with(raw,ready,PKG,args[-1])
            with patch.object(L,'require_unsigned_apk'),patch.object(L,'manifest_info',side_effect=ValueError('other malformed field')),patch.object(L,'repair_unsigned_apk') as repair:
                with self.assertRaisesRegex(ValueError,'other malformed'):L.validate_unsigned(*args)
                repair.assert_not_called()
    def test_prepared_and_approval_digest_mismatch(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'approval.json';prep={'source_tree':TREE,'package':PKG,'version':'1.2.3','codes':{'arm64-v8a':42,'armeabi-v7a':41}}
            data={'owner_authorized_signing':True,'professional_playtest_passed':True,'rights_review_passed':True,'both_store_identities_confirmed':True,**prep,'expected_cert_sha256':CERT,'evidence_reference':'synthetic fixture only'};p.write_text(json.dumps(data));p.chmod(0o600);L.approval_record(p,L.digest(p),prep,CERT)
            with self.assertRaisesRegex(ValueError,'digest mismatch'):L.approval_record(p,'1'*64,prep,CERT)
            data['professional_playtest_passed']=False;p.write_text(json.dumps(data))
            with self.assertRaisesRegex(ValueError,'approval and playtest'):L.approval_record(p,L.digest(p),prep,CERT)
            with self.assertRaises(OSError):L.validate_prepared(Path(d),'1'*64,Path('zipalign'),Path('sdk'))
    def test_apksigner_certificate_and_schemes(self):
        ok='Verified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): true\nNumber of signers: 1\nSigner #1 certificate DN: CN=Publisher\nSigner #1 certificate SHA-256 digest: '+CERT+'\n'
        self.assertEqual(L.signer_fingerprint(ok),CERT)
        for x in [ok.replace('signers: 1','signers: 2'),ok.replace('v3): true','v3): false'),ok.replace('CN=Publisher','CN=Android Debug')]:
            # use full v3 phrase because apksigner format includes a space
            if x==ok:x=ok.replace('Scheme v3): true','Scheme v3): false')
            with self.assertRaises(ValueError):L.signer_fingerprint(x)
    def test_signed_payload_no_changes_except_signature_metadata(self):
        with tempfile.TemporaryDirectory() as d:
            a=Path(d)/'unsigned.apk';b=Path(d)/'signed.apk'
            def make(p,payload,extra=False):
                with zipfile.ZipFile(p,'w') as z:
                    z.writestr('AndroidManifest.xml',payload);z.writestr('assets/game.gdc',b'synthetic payload')
                    if extra:z.writestr('META-INF/KEY.SF',b'synthetic signature metadata')
            make(a,b'manifest');make(b,b'manifest',True);L.same_signed_payload(a,b)
            make(b,b'changed',True)
            with self.assertRaisesRegex(ValueError,'modified payload'):L.same_signed_payload(a,b)
    def test_signing_only_after_explicit_approval_mocked(self):
        with tempfile.TemporaryDirectory() as d:
            work=Path(d);args=argparse.Namespace(confirm_private_local=True,confirm_signing=True,private_dir=work,expected_cert_sha256=CERT,sdk=work,prepared_sha256='1'*64,approval_record=work/'approval',approval_sha256='2'*64)
            with patch.object(L,'local_only'),patch.object(L,'private_directory',return_value=work),patch.object(L,'toolchain',return_value=work),patch.object(L,'validate_prepared',return_value={}),patch.object(L,'approval_record',side_effect=ValueError('not approved')),patch.object(L,'signing_env') as env,patch.object(L,'checked') as checked:
                with self.assertRaisesRegex(ValueError,'not approved'):L.sign(args)
                env.assert_not_called();checked.assert_not_called()
    def test_mock_full_signing_transaction_and_no_password_argv(self):
        # Pure fake data/processes, no valid key, APK signing or device action.
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);work=root/'private';work.mkdir(mode=0o700)
            fake=root/'ordinary-test-fixture.txt';fake.write_text('NOT a release key');fake.chmod(0o600)
            prep={'source_tree':TREE,'package':PKG,'version':'1.2.3','codes':{'arm64-v8a':42,'armeabi-v7a':41},'artifacts':{}}
            for abi in L.ABIS:
                before=work/f'checked-UNSIGNED-{abi}.apk';prep['artifacts'][abi]={'file':before.name}
                with zipfile.ZipFile(before,'w') as z:z.writestr('AndroidManifest.xml',b'synthetic manifest');z.writestr('assets/game.gdc',abi.encode())
            args=argparse.Namespace(confirm_private_local=True,confirm_signing=True,private_dir=work,expected_cert_sha256=CERT,sdk=root,prepared_sha256='1'*64,approval_record=root/'approval',approval_sha256='2'*64,keystore=fake,key_alias='release-alias',java_home=root)
            cert='Owner: CN=Publisher\nEntry type: PrivateKeyEntry\n SHA256: '+':'.join([CERT[i:i+2] for i in range(0,64,2)])+'\n'
            verify='Verified using v2 scheme (APK Signature Scheme v2): true\nVerified using v3 scheme (APK Signature Scheme v3): true\nNumber of signers: 1\nSigner #1 certificate DN: CN=Publisher\nSigner #1 certificate SHA-256 digest: '+CERT+'\n'
            runs=[]
            def fake_tool(cmd,**kwargs):
                cmd=[str(x) for x in cmd];runs.append((cmd,kwargs.get('env',{})))
                if 'keytool' in cmd[0]:return cert
                if 'apksigner' in cmd[0] and cmd[1]=='sign':
                    out=Path(cmd[cmd.index('--out')+1]);before=Path(cmd[-1]);self.assertEqual(cmd[cmd.index('--ks-pass')+1],'env:DIVSLAYER_KEYSTORE_PASSWORD');self.assertEqual(cmd[cmd.index('--key-pass')+1],'env:DIVSLAYER_KEY_PASSWORD')
                    with zipfile.ZipFile(before) as a,zipfile.ZipFile(out,'w') as b:
                        for n in a.namelist():b.writestr(n,a.read(n))
                        b.writestr('META-INF/KEY.SF',b'synthetic marker only')
                    return ''
                if 'apksigner' in cmd[0] and cmd[1]=='verify':return verify
                return ''
            with patch.object(L,'local_only'),patch.object(L,'toolchain',return_value=root),patch.object(L,'validate_prepared',return_value=prep),patch.object(L,'approval_record'),patch.object(L,'signing_env',return_value={'DIVSLAYER_KEYSTORE_PASSWORD':'fake-store-password','DIVSLAYER_KEY_PASSWORD':'fake-key-password'}),patch.object(L,'checked',side_effect=fake_tool),patch.object(L,'apk_audit',return_value={'ok':True}):
                L.sign(args)
            self.assertTrue((work/'signed'/'signed.json').is_file());self.assertEqual(len(list((work/'signed').glob('*.apk'))),2)
            self.assertEqual(sum(cmd[1]=='sign' for cmd,env in runs if 'apksigner' in cmd[0]),2)
            for cmd,env in runs:
                self.assertNotIn('fake-store-password',' '.join(cmd));self.assertNotIn('fake-key-password',' '.join(cmd))
                if 'zipalign' in cmd[0]:self.assertNotIn('DIVSLAYER_KEY_PASSWORD',env)

    def test_passwords_env_only_and_zipalign_clean_env(self):
        with patch.dict(L.os.environ,{'DIVSLAYER_KEYSTORE_PASSWORD':'synthetic-not-a-real-password','DIVSLAYER_KEY_PASSWORD':'mock-password','PATH':'/x'},clear=True):
            env=L.signing_env(Path('/sdk'));self.assertEqual(env['DIVSLAYER_KEY_PASSWORD'],'mock-password')
            with patch.object(L,'checked') as runner:L.zipalign_without_secrets(Path('/artifact.apk'),Path('/zipalign'),Path('/sdk'));self.assertNotIn('DIVSLAYER_KEY_PASSWORD',runner.call_args.kwargs['env']);self.assertEqual(runner.call_args.args[0],[Path('/zipalign'),'-c','-P','16','4',Path('/artifact.apk')])
        with patch.dict(L.os.environ,{},clear=True):
            with self.assertRaises(ValueError):L.signing_env(Path('/sdk'))

if __name__=='__main__':unittest.main()
