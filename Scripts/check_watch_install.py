"""Read-only Mac diagnostics. Run with a built Stride.app path (or omit to inspect the newest).
Optional second argument: the physical Watch UDID, to check provisioning coverage locally.
Never reads private keys or changes trust, pairing, signing or device state.
"""
from pathlib import Path
import datetime, plistlib, subprocess, sys

if sys.platform != 'darwin':
    raise SystemExit('Run this diagnostic on the Mac that builds Stride.')

def command(args):
    result = subprocess.run(args, capture_output=True, text=True)
    return result.returncode, result.stdout + result.stderr

def plist(path):
    return plistlib.loads(path.read_bytes())

if len(sys.argv) > 1:
    app = Path(sys.argv[1]).expanduser()
else:
    candidates = list((Path.home()/'Library/Developer/Xcode/DerivedData').glob('Stride-*/Build/Products/Debug-iphoneos/Stride.app'))
    if not candidates:
        raise SystemExit('No built physical-iPhone Stride.app found. Build the Stride scheme on your iPhone first, or supply its .app path.')
    app = max(candidates, key=lambda item: item.stat().st_mtime)
watch_udid = sys.argv[2] if len(sys.argv) > 2 else None
if not (app/'Info.plist').is_file():
    raise SystemExit('Supply a built Stride.app, not the source project.')
print('Inspecting:', app)
phone = plist(app/'Info.plist')
print('Phone bundle:', phone.get('CFBundleIdentifier'))
print('Phone version/build:', phone.get('CFBundleShortVersionString'), phone.get('CFBundleVersion'))
watch_apps = list((app/'Watch').glob('*.app'))
if len(watch_apps) != 1:
    raise SystemExit('FAIL: expected exactly one embedded Watch app; found ' + str(len(watch_apps)))
watch = watch_apps[0]
winfo = plist(watch/'Info.plist')
checks = {
    'Watch companion points to phone': winfo.get('WKCompanionAppBundleIdentifier') == phone.get('CFBundleIdentifier'),
    'Watch bundle has phone prefix': winfo.get('CFBundleIdentifier', '').startswith(phone.get('CFBundleIdentifier', '') + '.'),
    'Versions match': winfo.get('CFBundleShortVersionString') == phone.get('CFBundleShortVersionString'),
    'Builds match': winfo.get('CFBundleVersion') == phone.get('CFBundleVersion'),
    'Watch app flag present': winfo.get('WKApplication') is True,
}
for name, passed in checks.items(): print(('PASS: ' if passed else 'FAIL: ') + name)
for name, bundle in [('iPhone', app), ('Watch', watch)]:
    code, output = command(['/usr/bin/codesign', '--verify', '--deep', '--strict', str(bundle)])
    print(('PASS: ' if code == 0 else 'FAIL: ') + name + ' local signature verification')
    if code != 0: print(output.strip())
    profile = bundle/'embedded.mobileprovision'
    if not profile.exists():
        print(name + ': no embedded development profile (normal for some distribution builds).'); continue
    result = subprocess.run(['/usr/bin/security', 'cms', '-D', '-i', str(profile)], capture_output=True)
    if result.returncode:
        print('FAIL: cannot decode ' + name + ' profile'); continue
    data = plistlib.loads(result.stdout)
    expiry = data.get('ExpirationDate')
    devices = data.get('ProvisionedDevices', [])
    entitlements = data.get('Entitlements', {})
    print(name + ' profile team:', ', '.join(data.get('TeamIdentifier', [])))
    print(name + ' application identifier:', entitlements.get('application-identifier'))
    print(name + ' profile expires:', expiry)
    print(name + ' registered device count:', len(devices))
    if expiry and expiry < datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None): print('FAIL: profile expired')
    if name == 'Watch' and watch_udid:
        print(('PASS: ' if watch_udid in devices else 'FAIL: ') + 'Watch UDID is covered by the profile')
    elif name == 'Watch': print('Watch coverage unknown: provide the physical Watch UDID as the second argument to check it.')
print('\nDeveloper-tool path:')
print(command(['/usr/bin/xcode-select', '-p'])[1].strip())
print('\nDevice discovery (physical Watch must appear here for direct Xcode deployment):')
print(command(['/usr/bin/xcrun', 'devicectl', 'list', 'devices'])[1].strip())
print('\nLocal signature verification does not prove that watchOS trusts the build. Missing Watch discovery, Developer Mode and device provisioning still require Mac/device setup. No changes were made.')
