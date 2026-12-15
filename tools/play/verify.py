"""Inspect the actual bundle manifest and packaged assets after Gradle merging."""
import os
import re
import subprocess
import sys
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path
from prepare import ANDROID as A, PACKAGE, require, approved, APP, REWARD, INTER
from publish import AAB


def inspect(manifest, files, code, config):
    root = ET.fromstring(manifest)
    require(root.get('package') == PACKAGE and root.get(A+'versionCode') == str(code), 'package/version')
    require(int(root.find('uses-sdk').get(A+'targetSdkVersion')) >= 36, 'target API')
    app = root.find('application')
    require(app.get(A+'debuggable') != 'true' and app.get(A+'usesCleartextTraffic') == 'false', 'release flags')
    require(app.get(A+'allowBackup') == 'true' and app.get(A+'dataExtractionRules')
            and app.get(A+'fullBackupContent'), 'selective backup')
    permissions = {item.get(A+'name') for item in root.findall('uses-permission')}
    require({'android.permission.INTERNET', 'android.permission.VIBRATE',
             'com.android.vending.BILLING'} <= permissions, 'permissions')
    meta = {item.get(A+'name'): item.get(A+'value') for item in app.findall('meta-data')}
    require(meta.get('com.google.android.play.billingclient.version') == '9.2.1', 'Billing SDK')
    require(meta.get('firebase_analytics_collection_enabled') == 'false', 'analytics default')
    require(not any(p.get(A+'name') == 'com.google.firebase.provider.FirebaseInitProvider'
                    for p in app.findall('provider')), 'manual Firebase initialization')
    names = files.namelist()
    require(any(name.endswith('.etc2.ctex') for name in names), 'ETC2 textures')
    require(not any(re.search(r'chest_animation\d+\.png|flush_\d+\.png|google-services\.json|'
                              r'\.jks$|\.keystore$|\.pem$|\.p12$|/tests/', name) for name in names),
            'forbidden assets or secrets')
    require('base/lib/arm64-v8a/libgodot_android.so' in names, 'ARM64')
    admob = 'com.google.android.gms.ads.APPLICATION_ID'
    plugin = 'org.godotengine.plugin.v2.SundreamStore'
    if config is None:
        require(admob not in meta and plugin not in meta, 'credential-free check')
        return
    require(meta.get(admob) == config[APP] and meta.get(plugin) == 'pl.sundreamsoftware.store.StorePlugin',
            'AdMob app and Godot plugin')
    resources = files.read('base/resources.pb')
    require(all(config[k].encode() in resources for k in ('BILLING_URL','google_app_id','project_id')),
            'Firebase and server resources')
    policy, = [name for name in names if name.endswith('-policy.res')]
    raw = files.read(policy)
    require(all(config[k].encode() in raw for k in (REWARD, INTER, 'PRIVACY_URL'))
            and b'3940256099942544' not in raw, 'packaged ad units and privacy URL')


if __name__ == '__main__':
    check = sys.argv[1:] == ['build-check']
    require(check or sys.argv[1:] == ['release'], 'verification mode')
    tool = ['java', '-jar', str(Path(os.environ['RUNNER_TEMP']) / 'bundletool.jar')]
    bundle = '--bundle=' + str(AAB)
    subprocess.run(tool + ['validate', bundle], stdout=subprocess.DEVNULL, check=True)
    xml = subprocess.check_output(tool + ['dump', 'manifest', bundle, '--module=base'])
    with zipfile.ZipFile(AAB) as z:
        inspect(xml, z, 1 if check else int(os.environ['VERSION_CODE']), None if check else approved(os.environ))
    print('Bundle validation passed')
