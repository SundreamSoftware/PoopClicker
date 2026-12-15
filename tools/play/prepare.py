"""Stage Android services in a clean, disposable editor checkout only."""
import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

PACKAGE = 'pl.sundreamsoftware.poopclicker'
APP = 'ADMOB_APP_ID'
REWARD = 'ADMOB_REWARDED_ID'
INTER = 'ADMOB_INTERSTITIAL_ID'
NATIVE = Path(__file__).parent / 'native'
GODOT = Path('godot')
BUILD = GODOT / 'android/build'
ANDROID = '{http://schemas.android.com/apk/res/android}'
TOOLS = '{http://schemas.android.com/tools}'
ET.register_namespace('android', ANDROID[1:-1])
ET.register_namespace('tools', TOOLS[1:-1])


def require(ok, field):
    if not ok:
        raise ValueError(f'Invalid or missing {field}')


def config(env):
    def field(name, pattern):
        value = env.get(name, '')
        require(re.fullmatch(pattern, value) and
                not re.search(r'demo|sample|example|placeholder|localhost|changeme', value, re.I), name)
        return value

    publisher = field('ADMOB_PUBLISHER_ID', r'pub-[0-9]{16}')
    require(publisher != 'pub-3940256099942544' and len(set(publisher[4:])) > 2, 'AdMob owner')
    prefix = 'ca-app-' + publisher
    data = {k: field(k, prefix + ('~' if k == APP else '/') + '[0-9]{10}') for k in (APP, REWARD, INTER)}
    require(data[REWARD] != data[INTER] and all(len(set(v[-10:])) > 1 for v in data.values()), 'ad units')
    data['PRIVACY_URL'] = field('PRIVACY_URL', r'https://(?:[a-z0-9-]+\.)*sundreamsoftware\.pl/[a-zA-Z0-9_./-]+')
    data['BILLING_URL'] = field('BILLING_URL', r'https://[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:run\.app|sundreamsoftware\.pl)')
    project = field('FIREBASE_PROJECT_ID', r'[a-z][a-z0-9-]{4,28}[a-z0-9]')
    try:
        doc = json.loads(base64.b64decode(env['GOOGLE_SERVICES_JSON_BASE64'], validate=True))
        info = doc['project_info']
        require(info['project_id'] == project and 'private_key' not in doc, 'project')
        client, = [c for c in doc['client'] if c['client_info']['android_client_info']['package_name'] == PACKAGE]
        app = client['client_info']['mobilesdk_app_id']
        key, = client['api_key']
        number = info['project_number']
        require(re.fullmatch(r'[0-9]{6,20}', number) and
                re.fullmatch('1:' + number + ':android:[a-f0-9]{12,64}', app), 'Firebase app')
        require(re.fullmatch(r'AIza[\w-]{35}', key['current_key']), 'Firebase Android key')
        data.update(project_id=project, google_app_id=app, google_api_key=key['current_key'],
                    gcm_defaultSenderId=number)
    except (ValueError, KeyError, TypeError, AttributeError):
        raise ValueError('Invalid Firebase Android client or project') from None
    # Second-person approval locks the entire set, including both ad placements.
    return data


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()


def approved(env):
    data = config(env)
    require(fingerprint(data) == env.get('PLAY_CONFIG_SHA256'), 'approved public configuration digest')
    return data


def stage(data, code):
    require(not BUILD.exists(), 'clean Android template directory')
    home = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share'))
    templates = home / 'godot/export_templates/4.7.2.stable'
    BUILD.mkdir(parents=True)
    subprocess.run(['unzip', '-q', str(templates / 'android_source.zip'), '-d', str(BUILD)], check=True)
    shutil.copyfile(templates / 'version.txt', BUILD.parent / '.build_version')
    (BUILD / '.gdignore').touch()
    main = BUILD / 'src/main'
    java = main / 'java/pl/sundreamsoftware/store'
    java.mkdir(parents=True)
    for path in NATIVE.glob('*.java'):
        shutil.copy(path, java)
    shutil.copy(NATIVE / 'store.gradle', BUILD)
    with (BUILD / 'build.gradle').open('a') as f:
        f.write("\napply from: 'store.gradle'\n")
    for folder in ('xml', 'values'):
        (main / 'res' / folder).mkdir(parents=True, exist_ok=True)
    for file in ('backup.xml', 'extraction.xml'):
        shutil.copy(NATIVE / file, main / 'res/xml')
    manifest = main / 'AndroidManifest.xml'
    tree = ET.parse(manifest)
    app = tree.find('application')
    app.set(ANDROID + 'allowBackup', 'true')
    app.set(ANDROID + 'fullBackupContent', '@xml/backup')
    app.set(ANDROID + 'dataExtractionRules', '@xml/extraction')
    app.set(ANDROID + 'usesCleartextTraffic', 'false')
    for key in ('INTERNET', 'ACCESS_NETWORK_STATE', 'com.android.vending.BILLING'):
        perm = key if '.' in key else 'android.permission.' + key
        ET.SubElement(tree.getroot(), 'uses-permission', {ANDROID+'name': perm})
    flags = {
        'firebase_analytics_collection_enabled': 'false',
        'google_analytics_default_allow_analytics_storage': 'false',
        'google_analytics_default_allow_ad_storage': 'false',
        'google_analytics_default_allow_ad_user_data': 'false',
        'google_analytics_default_allow_ad_personalization_signals': 'false',
        'google_analytics_adid_collection_enabled': 'false',
        'com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT': 'true',
    }
    # Initialize Firebase explicitly. Never carry a remembered Analytics opt-in across startup.
    ET.SubElement(app, 'provider', {ANDROID+'name': 'com.google.firebase.provider.FirebaseInitProvider',
                                   ANDROID+'authorities': PACKAGE + '.firebaseinitprovider', TOOLS+'node': 'remove'})
    resources = ET.Element('resources')
    if data:
        flags['org.godotengine.plugin.v2.SundreamStore'] = 'pl.sundreamsoftware.store.StorePlugin'
        flags['com.google.android.gms.ads.APPLICATION_ID'] = data[APP]
        for k in ('google_app_id', 'project_id', 'google_api_key', 'gcm_defaultSenderId', 'BILLING_URL'):
            ET.SubElement(resources, 'string', name=k.lower() if k == 'BILLING_URL' else k,
                          translatable='false').text = data[k]
        with (GODOT / 'platform/policy.tres').open('a') as f:
            f.write('\nandroid_analytics = true\n')
            for k, attr in [(REWARD,'android_rewarded_unit'), (INTER,'android_interstitial_unit'),
                            ('PRIVACY_URL','privacy_url')]:
                f.write(f'{attr} = "{data[k]}"\n')
    else:
        # Compile and merge the real SDKs in PRs without initializing or signing anything.
        ET.SubElement(app, 'provider', {ANDROID+'name': 'com.google.android.gms.ads.MobileAdsInitProvider',
                                       ANDROID+'authorities': PACKAGE + '.mobileadsinitprovider', TOOLS+'node': 'remove'})
    for k, v in flags.items():
        ET.SubElement(app, 'meta-data', {ANDROID+'name': k, ANDROID+'value': v})
    tree.write(manifest, encoding='utf-8', xml_declaration=True)
    ET.ElementTree(resources).write(main / 'res/values/play_config.xml', encoding='utf-8')
    # ETC2 is core on GLES3. Limit this tradeoff to opaque full-screen Android art.
    for texture in (GODOT / 'assets/P4_environments').glob('*.png.import'):
        texture.write_text(texture.read_text().replace('compress/mode=1', 'compress/mode=2'))
    preset = GODOT / 'export_presets.cfg'
    before, aab = preset.read_text().split('[preset.3.options]')
    require('version/code=1\n' in aab and 'package/signed=false' in aab, 'unsigned base preset')
    preset.write_text(before + '[preset.3.options]' + aab.replace('version/code=1\n',
                      f'version/code={code}\nuser_data_backup/allow=true\npermissions/internet=true\n'))


if __name__ == '__main__':
    if sys.argv[1:] == ['fingerprint']:
        print(fingerprint(config(os.environ)))
    elif sys.argv[1:] == ['build-check']:
        stage(None, 1)
    elif sys.argv[1:] == ['release']:
        code = int(os.environ['VERSION_CODE'])
        require(1 < code <= 2100000000, 'version code')
        stage(approved(os.environ), code)
    else:
        sys.exit('Use fingerprint, build-check or release')
