import os
import plistlib
import re
import sys
import zipfile
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
SAMPLE_APP = 'ca-app-pub-3940256099942544~1458002511'
TEST_PUBLISHER = 'ca-app-pub-3940256099942544'

def fail(message):
    raise SystemExit(message)

def validate(mode, env):
    if mode not in ('test', 'production'):
        fail('Modo invalido')
    if mode == 'test':
        return SAMPLE_APP
    app = env.get('ADMOB_IOS_APP_ID', '')
    if not re.fullmatch(r'ca-app-pub-\d{16}~\d{10}', app) or app.startswith(TEST_PUBLISHER):
        fail('ADMOB_IOS_APP_ID: falta un ID real de la app iOS de AdMob')
    android_manifest = (ROOT / 'android/app/src/main/AndroidManifest.xml').read_text(encoding='utf-8')
    if app in android_manifest:
        fail('ADMOB_IOS_APP_ID es el ID de Android; usa el de iOS')
    publisher = app.split('~')[0]
    for key in ('REWARDED_AD_UNIT_IOS', 'PAUSABOX_INTERSTITIAL_IOS_ID', 'CANICAS_REWARDED_IOS_ID', 'GATE_INTERSTITIAL_IOS'):
        val = env.get(key, '')
        if not val and key in ('CANICAS_REWARDED_IOS_ID', 'GATE_INTERSTITIAL_IOS'):
            continue
        if val in ('ca-app-pub-3419321137331797/5921028512', 'ca-app-pub-3419321137331797/2050523117'):
            fail(f'{key}: no reutilices los bloques de Android')
        if not re.fullmatch(r'ca-app-pub-\d{16}/\d{10}', val) or val.split('/')[0] != publisher:
            fail(f'{key}: falta un bloque real del mismo editor AdMob')
    if env['REWARDED_AD_UNIT_IOS'] == env['PAUSABOX_INTERSTITIAL_IOS_ID']:
        fail('Recompensado e intersticial deben ser bloques distintos')
    if env.get('CANICAS_REWARDED_IOS_ID') and env.get('CANICAS_REWARDED_IOS_ID') in {env['PAUSABOX_INTERSTITIAL_IOS_ID'], env.get('GATE_INTERSTITIAL_IOS', '')}:
        fail('El bloque de Canicas no puede ser intersticial')
    if env.get('GATE_INTERSTITIAL_IOS') and env.get('GATE_INTERSTITIAL_IOS') in {env['REWARDED_AD_UNIT_IOS'], env.get('CANICAS_REWARDED_IOS_ID', '')}:
        fail('El bloque de Porteria no puede ser recompensado')
    for key in ('PAUSABOX_PRIVACY_URL', 'PAUSABOX_TERMS_URL'):
        val = env.get(key, '')
        if not val and key == 'PAUSABOX_TERMS_URL':
            continue
        url = urlparse(val)
        if url.scheme != 'https' or not url.netloc or url.hostname in ('example.com', 'example.org', 'localhost'):
            fail(f'{key}: configura una URL publica HTTPS real')
    product = env.get('PAUSABOX_IOS_PREMIUM_ID', 'pausabox_premium')
    if not re.fullmatch(r'[A-Za-z0-9_.-]+', product):
        fail('PAUSABOX_IOS_PREMIUM_ID invalido')
    return app

def main():
    mode = os.getenv('PAUSABOX_BUILD_MODE', 'production')
    app = validate(mode, os.environ)
    if '--verify-ipa' in sys.argv:
        paths = list((ROOT/'build/ios/ipa').glob('*.ipa'))
        if len(paths) != 1:
            fail('Se esperaba exactamente un IPA')
        with zipfile.ZipFile(paths[0]) as z:
            entries = [n for n in z.namelist() if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', n)]
            if len(entries) != 1:
                fail('No se encontro el Info.plist principal en el IPA')
            info = plistlib.loads(z.read(entries[0]))
            if info.get('GADApplicationIdentifier') != app or info.get('CFBundleIdentifier') != 'com.mariobautista.pausabox':
                fail('IPA con App ID incorrecto')
            version = re.search(r'^version:\s*([^+\s]+)', (ROOT/'pubspec.yaml').read_text(encoding='utf-8'), re.M)
            if not version or info.get('CFBundleShortVersionString') != version.group(1):
                fail('IPA con version comercial distinta a pubspec.yaml')
            build = os.environ.get('APP_STORE_BUILD_NUMBER')
            if build and str(info.get('CFBundleVersion')) != build:
                fail('IPA con numero de compilacion incorrecto')
            if not info.get('CFBundleIcons', {}).get('CFBundlePrimaryIcon', {}).get('CFBundleIconName'):
                fail('IPA sin icono principal registrado')
            if not info.get('UIApplicationSceneManifest') or not info.get('SKAdNetworkItems'):
                fail('IPA sin configuracion de escenas o atribucion')
            if entries[0].replace('Info.plist', 'PrivacyInfo.xcprivacy') not in z.namelist():
                fail('IPA sin manifiesto de privacidad principal')
        print('IPA validado: identificadores, UIScene y manifiesto')
        return
    path = ROOT/'ios/Runner/Info.plist'
    data = plistlib.loads(path.read_bytes())
    data['GADApplicationIdentifier'] = app
    path.write_bytes(plistlib.dumps(data, sort_keys=False))
    print(f'Configuracion iOS validada: {mode}')

if __name__ == '__main__':
    main()
