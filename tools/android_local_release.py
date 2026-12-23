"""Local-only, two-stage split APK release preparation and authorized signing.
No network, no CI, no uploads. Run prepare and archive verification before an
owner-authorized sign step; never use debug keys or candidate package IDs.
"""
from __future__ import annotations

import argparse
import configparser
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
import zipfile

if __package__:
    from .android_release_apk_audit import apk_audit,manifest_info,verify_zipalign,require
    from .android_unsigned_provider_repair import require_unsigned_apk,repair_unsigned_apk
else:
    from android_release_apk_audit import apk_audit,manifest_info,verify_zipalign,require
    from android_unsigned_provider_repair import require_unsigned_apk,repair_unsigned_apk

GODOT_SHA256='8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e'
TEMPLATE_SHA256='6d1bb2cfa126a1b1c87e064a35b3cbd181bef0ec784dec1efd1d64dffa8be6cb'
# Verified official AOSP prebuilt mirror commit 59e1753c1176223ea51525696f3c3c1f5699199f.
BUILD_TOOL_SHA256={
    'aapt':'c076aeeee8bd3ce58395a093747202265ab80c6c12e59358f598a30a81fde13b',
    'aapt2':'1a6a396b9cd071f7040071fdd108718cb98c3c9f4960044f373b288993d19eb7',
    'apksigner':'b47549e373b895ce6ca620d0c7887e674d9615ffa837a86ac601dcfd04adb0f0',
    'zipalign':'c5f559e946de5a9e7d58792181db20383b228877812136bc469d97ae00a43b0a',
    'lib/apksigner.jar':'3716d9311e55d2b0918a2fd9d54ba9e406c5f6abeea700b287f11259bc163dec',
    'lib64/libc++.so':'96a19cd2154a4423a61f8444e5d3148a608fa3033bc1a22285d19855a950d05a',
    'lib64/libc++.so.1':'7eb2812ec39ab5c31f2fc9f906f412c713e76e0d07d6a6911108c7f886e24945',
}
ABIS=('arm64-v8a','armeabi-v7a')
SIGNATURE_ENTRY=re.compile(r'META-INF/(?:MANIFEST\.MF|SIG-[^/]+|[^/]+\.(?:SF|RSA|DSA|EC))',re.I)
HEX40=re.compile(r'[0-9a-f]{40}'); HEX64=re.compile(r'[0-9a-f]{64}')


def digest(path):
    with Path(path).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()


def local_only(confirmed):
    require(confirmed,'explicit local-only private-output acknowledgement required')
    require(not any(os.environ.get(k) for k in ('GITHUB_ACTIONS','GITLAB_CI','CI','BUILD_BUILDID','JENKINS_URL')),'refusing automated/CI execution')


def private_directory(path, *, new=False, outside=None):
    p=Path(path).absolute();require(not p.is_symlink(),'private output directory cannot be a symlink')
    if outside is not None: require(not p.resolve().is_relative_to(Path(outside).resolve()),'output directory must be outside source checkout')
    if new:p.mkdir(mode=0o700,parents=False,exist_ok=False)
    require(p.is_dir() and stat.S_IMODE(p.stat().st_mode)&0o077==0,'private directory must have permissions 0700 or stricter')
    require(p.stat().st_uid==os.getuid(),'private directory owner mismatch');return p.resolve()


def identity(package,version,arm64,armv7,previous):
    require(isinstance(package,str) and re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+',package),'invalid production package')
    lower=package.lower(); require(not any(x in {'qa','test','debug','candidate','example','sample','playtest','dev','demo'} for x in lower.split('.')) and not lower.startswith(('com.godot.','org.godot.','com.android.')),'QA/test/candidate/default package forbidden')
    require(isinstance(version,str) and re.fullmatch(r'(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)',version),'production version must be numeric major.minor.patch')
    require(version!='0.0.0','placeholder version forbidden')
    require(all(type(x) is int for x in (arm64,armv7,previous)) and 0<=previous<armv7<arm64<=2_100_000_000,'require ARM64 > ARMv7 > previously used maximum versionCode')
    return {ABIS[0]:arm64,ABIS[1]:armv7}


def checked(cmd, *, cwd=None,env=None,timeout=600,log=None):
    # Never print command output from signing subprocesses or arbitrary errors.
    result=subprocess.run([str(x) for x in cmd],cwd=cwd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=timeout,check=False)
    if log is not None:Path(log).write_bytes(result.stdout)
    require(result.returncode==0,f'local tool failed: {Path(cmd[0]).name} exit {result.returncode}')
    return result.stdout.decode('utf-8',errors='replace')


def write_json(path,value):
    p=Path(path);require(not p.exists(),'refusing to overwrite evidence')
    p.write_text(json.dumps(value,indent=2,sort_keys=True)+'\n',encoding='utf-8');return p


def safe_source_snapshot(repo,commit,tree,dest):
    require(HEX40.fullmatch(commit) and HEX40.fullmatch(tree),'exact 40-hex source commit and tree required')
    actual=checked(['git','-C',repo,'show','-s','--format=%T',commit]).strip();require(actual==tree,'frozen source tree mismatch')
    require(checked(['git','-C',repo,'cat-file','-t',commit]).strip()=='commit','not a source commit')
    tracked=checked(['git','-C',repo,'ls-tree','-r','--name-only','-z',commit]).split('\0')
    require(not any(re.search(r'(?i)(?:^|/)(?:signing|keystores?|\.env(?:\..*)?)(?:/|$)|\.(?:jks|keystore|p12|pfx|pem|key)$',n) for n in tracked if n),'frozen source contains potential signing material; refusing snapshot')
    dest.mkdir();archive=dest.parent/'source.tar'
    with archive.open('xb') as f:
        subprocess.run(['git','-C',str(repo),'archive','--format=tar',commit],stdout=f,stderr=subprocess.PIPE,check=True,timeout=180)
    with tarfile.open(archive) as t:
        members=t.getmembers()
        require(all(m.isfile() or m.isdir() for m in members),'source snapshot contains symlink/special file')
        t.extractall(dest,filter='data')
    archive.unlink()


def toolchain(sdk):
    tools=Path(sdk).resolve()/'build-tools'/'36.0.0'; props=(tools/'source.properties').read_text()
    require(re.search(r'^Pkg\.Revision\s*=\s*36\.0\.0\s*$',props,re.M),'official Android Build Tools 36.0.0 required')
    for name,expected in BUILD_TOOL_SHA256.items():require(digest(tools/name)==expected,f'Android build tool checksum mismatch: {name}')
    for exe in ('aapt','aapt2','apksigner','zipalign'):require((tools/exe).is_file() and os.access(tools/exe,os.X_OK),f'missing executable {exe}')
    return tools


def isolated_env(profile,sdk,java_home,tool_dir):
    env={k:os.environ[k] for k in ('PATH','LANG','LC_ALL','TZ') if k in os.environ}
    env.update({'HOME':str(profile/'home'),'XDG_DATA_HOME':str(profile/'data'),'XDG_CONFIG_HOME':str(profile/'config'),'XDG_CACHE_HOME':str(profile/'cache'),'XDG_STATE_HOME':str(profile/'state'),'ANDROID_HOME':str(sdk),'ANDROID_SDK_ROOT':str(sdk),'JAVA_HOME':str(java_home),'LD_LIBRARY_PATH':str(tool_dir/'lib64'),'GODOT_SILENCE_ROOT_WARNING':'1'})
    for k in ('HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','XDG_STATE_HOME'):Path(env[k]).mkdir(parents=True,exist_ok=True)
    return env


def create_unsigned_presets(template,out,package,version,codes):
    p=configparser.ConfigParser(interpolation=None);p.optionxform=str;p.read(template,encoding='utf-8')
    require(set(p.sections())=={'preset.0','preset.0.options','preset.1','preset.1.options'},'unexpected split preset structure')
    for i,abi in enumerate(ABIS):
        base=p[f'preset.{i}'];opt=p[f'preset.{i}.options']
        require(base['name']==f'"Android Unsigned Candidate {abi}"' and opt['package/signed']=='false' and opt['gradle_build/use_gradle_build']=='false' and opt['gradle_build/min_sdk']==opt['gradle_build/target_sdk']=='""','unsigned template invariant broken')
        require(all(opt.get(f'architectures/{x}')==('true' if x==abi else 'false') for x in (*ABIS,'x86','x86_64')),'split template ABI mismatch')
        require(all(opt.get(k)=='""' for k in ('keystore/debug','keystore/debug_user','keystore/debug_password','keystore/release','keystore/release_user','keystore/release_password')),'unexpected key in preset')
        require(opt['package/unique_name']=='"com.divslayer.release.candidate"' and opt['version/name']=='"1.0.0-candidate"','unexpected prototype identity')
        base['name']=f'"Android Unsigned Production {abi}"';base['export_path']=f'"build/android/Divslayer-UNSIGNED-{abi}.apk"'
        opt['package/unique_name']=json.dumps(package);opt['version/name']=json.dumps(version);opt['version/code']=str(codes[abi]);opt['package/signed']='false'
    with Path(out).open('x',encoding='utf-8') as f:p.write(f,space_around_delimiters=False)


def zipalign_without_secrets(path,zipalign,tool_dir):
    clean={k:os.environ[k] for k in ('PATH','LANG','LC_ALL','TZ') if k in os.environ}
    clean['LD_LIBRARY_PATH']=str(tool_dir/'lib64')
    checked([zipalign,'-c','-P','16','4',path],env=clean,timeout=120)


def validate_unsigned(raw,ready,package,version,code,abi,zipalign):
    require_unsigned_apk(raw)
    with zipfile.ZipFile(raw) as z:
        try:manifest_info(z.read('AndroidManifest.xml'))
        except ValueError as e:
            if not str(e).startswith('duplicate provider authority:'):raise
            # The repair itself refuses any other origin/pattern, signed APK,
            # shared string, unfamiliar manifest or non-single-attribute edit.
            repair_unsigned_apk(raw,ready,package,zipalign)
        else:shutil.copyfile(raw,ready)
    require_unsigned_apk(ready)
    report=apk_audit(ready,package=package,version_code=code,version_name=version,abis=[abi]);verify_zipalign(ready,zipalign)
    return report


def prepare(a):
    local_only(a.confirm_private_local);require(not any(k.startswith('GODOT_ANDROID_KEYSTORE_') or k in ('DIVSLAYER_KEYSTORE_PASSWORD','DIVSLAYER_KEY_PASSWORD') for k in os.environ),'prepare must not inherit signing-secret variables');codes=identity(a.package,a.version,a.arm64_code,a.armv7_code,a.previous_max_code)
    repo=a.repo.resolve();godot=a.godot.resolve();template=a.template.resolve();work=private_directory(a.private_dir,new=True,outside=repo);src=work/'source';profile=work/'profile';profile.mkdir()
    require(digest(godot)==GODOT_SHA256 and digest(template)==TEMPLATE_SHA256,'Godot 4.7.2 editor/template digest mismatch')
    sdk=a.sdk.resolve();tools=toolchain(sdk); env=isolated_env(profile,sdk,a.java_home.resolve(),tools)
    target=Path(env['XDG_DATA_HOME'])/'godot/export_templates/4.7.2.stable';target.mkdir(parents=True);shutil.copyfile(template,target/'android_release.apk');(target/'version.txt').write_text('4.7.2.stable\n')
    cfg=Path(env['XDG_CONFIG_HOME'])/'godot';cfg.mkdir(parents=True)
    # Paths are local operator arguments, encoded as strings rather than shell.
    (cfg/'editor_settings-4.7.tres').write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = '+json.dumps(str(a.java_home.resolve()))+'\nexport/android/android_sdk_path = '+json.dumps(str(sdk))+'\n')
    require(checked([godot,'--version'],env=env).strip()=='4.7.2.stable.official.ed1daf0bf','unexpected Godot editor version')
    safe_source_snapshot(repo,a.commit,a.tree,src)
    # No secret, account credential or keystore is read or inherited here.
    require(not (src/'export_presets.cfg').exists(),'frozen tree unexpectedly contains private export preset')
    create_unsigned_presets(src/'ci/android-release-unsigned-split-presets.cfg',src/'export_presets.cfg',a.package,a.version,codes)
    checked([sys.executable,'-B','tools/asset_audit.py'],cwd=src,env=env,log=work/'asset-audit.log')
    evidence=json.loads(checked([sys.executable,'-B','tools/release_evidence_audit.py','--json'],cwd=src,env=env,log=work/'source-rights-metadata.json'))
    require(evidence['release_ready'],'source rights metadata has unresolved release blockers; hold')
    def godot_log(args,name):
        output=checked([godot,'--headless','--path',src,*args],cwd=src,env=env,log=work/name,timeout=1200)
        require(not re.search(r'SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script|ERROR: Failed to create an autoload|Export failed',output),'Godot reported import/export failure')
    godot_log(['--editor','--import'],'import.log')
    # Existing validator's subprocess must see verified tool libraries only.
    old_ld=os.environ.get('LD_LIBRARY_PATH');os.environ['LD_LIBRARY_PATH']=str(tools/'lib64')
    try:
        artifacts={}
        for abi in ABIS:
            raw=work/f'raw-UNSIGNED-{abi}.apk';ready=work/f'checked-UNSIGNED-{abi}.apk'
            godot_log(['--export-release',f'Android Unsigned Production {abi}',raw],f'export-{abi}.log')
            report=validate_unsigned(raw,ready,a.package,a.version,codes[abi],abi,tools/'zipalign')
            artifacts[abi]={'file':ready.name,'report':report,'raw_sha256':digest(raw)}
    finally:
        if old_ld is None:os.environ.pop('LD_LIBRARY_PATH',None)
        else:os.environ['LD_LIBRARY_PATH']=old_ld
    result={'schema':1,'stage':'unsigned-local-prepared','source_commit':a.commit,'source_tree':a.tree,'package':a.package,'version':a.version,'previous_max_code':a.previous_max_code,'codes':codes,'artifacts':artifacts,'godot_sha256':GODOT_SHA256,'template_sha256':TEMPLATE_SHA256,'build_tools':'36.0.0','note':'Unsigned; not installable, not store upload; no signing or runtime acceptance.'}
    path=write_json(work/'prepared.json',result);print(f'Prepared private unsigned APKs; prepared.json SHA256 {digest(path)}')


def signer_fingerprint(text):
    matches=re.findall(r'^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$',text,re.M)
    require(len(matches)==1 and re.search(r'^Number of signers:\s*1\s*$',text,re.M),'exactly one verified APK certificate required')
    require(re.search(r'^Verified using v2 scheme .*:\s*true\s*$',text,re.M) and re.search(r'^Verified using v3 scheme .*:\s*true\s*$',text,re.M),'APK must verify v2 and v3 signatures')
    require(not re.search(r'(?im)^Signer #1 certificate DN:.*\b(debug|qa|test|candidate)\b',text),'debug/test certificate identity prohibited')
    return matches[0].lower()


def same_signed_payload(unsigned,signed):
    with zipfile.ZipFile(unsigned) as a,zipfile.ZipFile(signed) as b:
        names=a.namelist();other=[n for n in b.namelist() if not SIGNATURE_ENTRY.fullmatch(n)]
        require(len(names)==len(set(names)) and len(b.namelist())==len(set(b.namelist())) and set(names)==set(other),'signed APK added/removed non-signature payload')
        require(a.testzip() is None and b.testzip() is None,'ZIP CRC failure after signing')
        for n in names:
            require(a.getinfo(n).compress_type==b.getinfo(n).compress_type and hashlib.sha256(a.read(n)).digest()==hashlib.sha256(b.read(n)).digest(),f'signing modified payload: {n}')


def approval_record(path,expected_hash,prep,fingerprint):
    path=Path(path);require(path.is_file() and not path.is_symlink() and stat.S_IMODE(path.stat().st_mode)&0o077==0 and path.stat().st_uid==os.getuid(),'owner acceptance record must be owner-only protected regular file')
    require(HEX64.fullmatch(expected_hash) and digest(path)==expected_hash,'owner acceptance record digest mismatch')
    x=json.loads(Path(path).read_text());required={'owner_authorized_signing':True,'professional_playtest_passed':True,'rights_review_passed':True,'both_store_identities_confirmed':True,'source_tree':prep['source_tree'],'package':prep['package'],'version':prep['version'],'codes':prep['codes'],'expected_cert_sha256':fingerprint}
    require(all(x.get(k)==v for k,v in required.items()),'explicit matching owner approval and playtest/rights/store evidence required')
    require(isinstance(x.get('evidence_reference'),str) and x['evidence_reference'].strip(),'record must cite actual reviewed QA and rights evidence')


def validate_prepared(work,expected_hash,zipalign,tool_dir):
    p=work/'prepared.json';require(HEX64.fullmatch(expected_hash) and digest(p)==expected_hash,'prepared evidence digest mismatch')
    prep=json.loads(p.read_text());require(prep.get('schema')==1 and prep.get('stage')=='unsigned-local-prepared' and HEX40.fullmatch(prep.get('source_tree','')) and HEX40.fullmatch(prep.get('source_commit','')),'invalid prepared evidence')
    codes=identity(prep['package'],prep['version'],prep['codes'][ABIS[0]],prep['codes'][ABIS[1]],prep['previous_max_code']);require(set(prep['artifacts'])==set(ABIS),'exactly two ABI artifacts required')
    for abi in ABIS:
        entry=prep['artifacts'][abi];require(entry['file']==f'checked-UNSIGNED-{abi}.apk','unsafe artifact path');apk=work/entry['file'];require(apk.is_file() and not apk.is_symlink(),'invalid prepared APK')
        require_unsigned_apk(apk);r=apk_audit(apk,package=prep['package'],version_code=codes[abi],version_name=prep['version'],abis=[abi]);zipalign_without_secrets(apk,zipalign,tool_dir);require(r==entry['report'],'prepared APK changed after review')
    return prep


def signing_env(tool_dir):
    env={k:os.environ[k] for k in ('PATH','LANG','LC_ALL','TZ') if k in os.environ};env['LC_ALL']='C';env['LD_LIBRARY_PATH']=str(tool_dir/'lib64')
    for name in ('DIVSLAYER_KEYSTORE_PASSWORD','DIVSLAYER_KEY_PASSWORD'):
        require(bool(os.environ.get(name)),'operator must provide both passwords securely via environment');env[name]=os.environ[name]
    return env


def sign(a):
    local_only(a.confirm_private_local);require(a.confirm_signing,'explicit signing confirmation required')
    work=private_directory(a.private_dir);require(not (work/'signed').exists(),'signed output directory already exists');fingerprint=a.expected_cert_sha256.lower();require(HEX64.fullmatch(fingerprint),'invalid expected cert fingerprint')
    tools=toolchain(a.sdk.resolve());old_ld=os.environ.get('LD_LIBRARY_PATH');os.environ['LD_LIBRARY_PATH']=str(tools/'lib64')
    try:
        prep=validate_prepared(work,a.prepared_sha256,tools/'zipalign',tools);approval_record(a.approval_record,a.approval_sha256,prep,fingerprint)
        env=signing_env(tools)
        key=a.keystore.absolute();require(key.is_file() and not key.is_symlink() and stat.S_IMODE(key.stat().st_mode)&0o077==0 and key.stat().st_uid==os.getuid(),'keystore must be owner-only protected regular file');require(not key.resolve().is_relative_to(work) and not key.resolve().is_relative_to(Path(__file__).resolve().parents[1]),'keystore must remain outside source/output')
        require(re.fullmatch(r'[A-Za-z0-9_.-]+',a.key_alias) and a.key_alias.lower() not in ('androiddebugkey','debug','test','qa'),'debug/test alias forbidden')
        # Inspect only after owner-attested exact approval. Passwords are NOT argv values.
        info=checked([a.java_home/'bin/keytool','-list','-v','-keystore',key,'-storepass:env','DIVSLAYER_KEYSTORE_PASSWORD','-alias',a.key_alias],env=env)
        cert=re.findall(r'^\s*SHA256:\s*([A-Fa-f0-9:]+)\s*$',info,re.M);require(len(cert)==1 and cert[0].replace(':','').lower()==fingerprint and 'PrivateKeyEntry' in info and not re.search(r'(?im)^Owner:.*\b(debug|qa|test|candidate)\b',info),'keystore certificate/entry mismatch or debug identity')
        with tempfile.TemporaryDirectory(prefix='.signed-stage-',dir=work) as stage:
            stage=Path(stage);artifacts={}
            for abi in ABIS:
                before=work/prep['artifacts'][abi]['file'];out=stage/f'Divslayer-{prep["version"]}-{abi}.apk'
                checked([tools/'apksigner','sign','--ks',key,'--ks-key-alias',a.key_alias,'--ks-pass','env:DIVSLAYER_KEYSTORE_PASSWORD','--key-pass','env:DIVSLAYER_KEY_PASSWORD','--v2-signing-enabled','true','--v3-signing-enabled','true','--out',out,before],env=env,timeout=240)
                verify=checked([tools/'apksigner','verify','--verbose','--print-certs',out],env=env,timeout=180);require(signer_fingerprint(verify)==fingerprint,'signed cert does not match approved identity')
                same_signed_payload(before,out);report=apk_audit(out,package=prep['package'],version_code=prep['codes'][abi],version_name=prep['version'],abis=[abi]);zipalign_without_secrets(out,tools/'zipalign',tools);artifacts[abi]={'file':out.name,'report':report,'certificate_sha256':fingerprint}
            # Both signed artifacts passed; no further mutation/re-alignment.
            meta={'schema':1,'stage':'signed-local-only','source_tree':prep['source_tree'],'package':prep['package'],'version':prep['version'],'prepared_sha256':a.prepared_sha256,'approval_sha256':a.approval_sha256,'artifacts':artifacts,'note':'No upload or store submission. Exact signed APKs still require post-sign phone acceptance.'}
            write_json(stage/'signed.json',meta)
            final=work/'signed';require(not final.exists(),'signed output unexpectedly exists');os.rename(stage,final)
    finally:
        if old_ld is None:os.environ.pop('LD_LIBRARY_PATH',None)
        else:os.environ['LD_LIBRARY_PATH']=old_ld
    print('Both signed APKs verified in private local directory; no upload or publication.')


def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='operation',required=True)
    common=argparse.ArgumentParser(add_help=False);common.add_argument('--private-dir',type=Path,required=True);common.add_argument('--sdk',type=Path,required=True);common.add_argument('--java-home',type=Path,required=True);common.add_argument('--confirm-private-local',action='store_true')
    q=sub.add_parser('prepare',parents=[common]);q.add_argument('--repo',type=Path,required=True);q.add_argument('--commit',required=True);q.add_argument('--tree',required=True);q.add_argument('--package',required=True);q.add_argument('--version',required=True);q.add_argument('--arm64-code',type=int,required=True);q.add_argument('--armv7-code',type=int,required=True);q.add_argument('--previous-max-code',type=int,required=True);q.add_argument('--godot',type=Path,required=True);q.add_argument('--template',type=Path,required=True)
    q=sub.add_parser('sign',parents=[common]);q.add_argument('--confirm-signing',action='store_true');q.add_argument('--prepared-sha256',required=True);q.add_argument('--approval-record',type=Path,required=True);q.add_argument('--approval-sha256',required=True);q.add_argument('--expected-cert-sha256',required=True);q.add_argument('--keystore',type=Path,required=True);q.add_argument('--key-alias',required=True)
    a=p.parse_args(argv);os.umask(0o077)
    try:(prepare if a.operation=='prepare' else sign)(a);return 0
    except (OSError,ValueError,TypeError,KeyError,AttributeError,zipfile.BadZipFile,tarfile.TarError,subprocess.SubprocessError) as e:
        # Exception messages may contain paths but never argv or subprocess stdout.
        if isinstance(e,subprocess.SubprocessError):print(f'NO-GO: {type(e).__name__} (tool output withheld)',file=sys.stderr)
        else:print(f'NO-GO: {e}',file=sys.stderr)
        return 1

if __name__=='__main__':raise SystemExit(main())
