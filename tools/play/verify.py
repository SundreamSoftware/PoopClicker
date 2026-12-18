"""Inspect the actual bundle manifest and packaged assets after Gradle merging."""
import os
import re
import subprocess
import sys
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path
from prepare import ANDROID as A, PACKAGE, require, approved, interstitial_config, APP, REWARD, INTER
from publish import AAB


def inspect(manifest, files, code, config, *, ads_only=False):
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
    require(meta.get('com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT') == 'true'
            and app.find(f"provider[@{A}name='com.google.android.gms.ads.MobileAdsInitProvider']") is not None
            and app.find(f"activity[@{A}name='com.google.android.gms.ads.AdActivity']") is not None,
            'AdMob provider, activity and delayed measurement')
    policy, = [name for name in names if name.endswith('-policy.res')]
    raw = files.read(policy)
    require(config[INTER].encode() in raw and b'3940256099942544' not in raw, 'packaged interstitial')
    if ads_only:
        require(raw.count(b'ca-app-pub-') == 1, 'single interstitial unit')
        return
    resources = files.read('base/resources.pb')
    require(all(config[k].encode() in resources for k in ('BILLING_URL','google_app_id','project_id')),
            'Firebase and server resources')
    require(all(config[k].encode() in raw for k in (REWARD, 'PRIVACY_URL')), 'rewarded unit and privacy URL')


if __name__ == '__main__':
    ads_only = sys.argv[1:2] == ['admob-check'] and len(sys.argv) <= 3
    if ads_only:
        config = interstitial_config(sys.argv[2] if len(sys.argv) == 3 else None)
        code = 1
    elif sys.argv[1:] == ['build-check']:
        config, code = None, 1
    else:
        require(sys.argv[1:] == ['release'], 'verification mode')
        config, code = approved(os.environ), int(os.environ['VERSION_CODE'])
    tool = ['java', '-jar', str(Path(os.environ['RUNNER_TEMP']) / 'bundletool.jar')]
    bundle = '--bundle=' + str(AAB)
    subprocess.run(tool + ['validate', bundle], stdout=subprocess.DEVNULL, check=True)
    xml = subprocess.check_output(tool + ['dump', 'manifest', bundle, '--module=base'])
    with zipfile.ZipFile(AAB) as z:
        inspect(xml, z, code, config, ads_only=ads_only)
    print('Bundle validation passed')
