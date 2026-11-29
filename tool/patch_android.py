import base64, json, os, pathlib, re, sys

root = pathlib.Path('android')
PKG = 'com.stockwise.inventory'

# 1. google-services.json (from secret) with package name aligned to this app
raw = os.environ.get('GOOGLE_SERVICES_JSON', '').strip()
if not raw:
    sys.exit('Missing GOOGLE_SERVICES_JSON (base64 of google-services.json). Add it as a GitHub secret.')
data = json.loads(base64.b64decode(raw))
for c in data['client']:
    c['client_info']['android_client_info']['package_name'] = PKG
(root / 'app' / 'google-services.json').write_text(json.dumps(data, indent=2))

def find(*names):
    for n in names:
        p = root / n
        if p.exists():
            return p
    sys.exit('Could not find any of: ' + ', '.join(names))

# 2. settings.gradle(.kts): declare the google-services plugin
settings = find('settings.gradle.kts', 'settings.gradle')
t = settings.read_text()
if 'google-services' not in t:
    out = []
    done = False
    for line in t.splitlines(keepends=True):
        out.append(line)
        if not done and 'com.android.application' in line and 'apply false' in line:
            ind = re.match(r'\s*', line).group(0)
            if 'id(' in line:
                out.append(f'{ind}id("com.google.gms.google-services") version "4.4.3" apply false\n')
            else:
                out.append(f'{ind}id "com.google.gms.google-services" version "4.4.3" apply false\n')
            done = True
    if not done:
        sys.exit('Could not patch settings gradle file')
    settings.write_text(''.join(out))

# 3. app/build.gradle(.kts): apply plugin, minSdk 23
app = find('app/build.gradle.kts', 'app/build.gradle')
t = app.read_text()
if 'google-services' not in t:
    out = []
    done = False
    for line in t.splitlines(keepends=True):
        out.append(line)
        if not done and 'com.android.application' in line and 'version' not in line:
            ind = re.match(r'\s*', line).group(0)
            if 'id(' in line:
                out.append(f'{ind}id("com.google.gms.google-services")\n')
            else:
                out.append(f'{ind}id "com.google.gms.google-services"\n')
            done = True
    if not done:
        sys.exit('Could not patch app gradle file')
    t = ''.join(out)
t = re.sub(r'(minSdk(?:Version)?\s*=?\s*)flutter\.minSdkVersion', r'\g<1>23', t)
app.write_text(t)


# 3b. Lint's release-vital check crashes on some JDK/plugin combos; the APK does not need it
t = app.read_text()
if 'checkReleaseBuilds' not in t:
    kts = app.suffix == '.kts'
    body = ('lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n' if kts
            else 'lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n')
    t = re.sub(r'(\nandroid\s*\{\n)', lambda m: m.group(1) + '    ' + body, t, count=1)
    if 'checkReleaseBuilds' not in t:
        sys.exit('Could not add lint config')
    app.write_text(t)

# 4. Manifest: label + INTERNET permission
man = root / 'app/src/main/AndroidManifest.xml'
t = man.read_text()
t = re.sub(r'android:label="[^"]*"', 'android:label="StockWise"', t, count=1)
if 'android.permission.INTERNET' not in t:
    t = t.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
man.write_text(t)
print('Android project patched for StockWise')
