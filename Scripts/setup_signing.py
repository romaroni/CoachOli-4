"""Configure all Stride targets from the existing signed iPhone app.
Run on Mac: python3 Scripts/setup_signing.py
Or explicitly: python3 Scripts/setup_signing.py --team-id ABC1234567
No Apple credentials, private keys, pairing or account settings are changed.
"""
import argparse, plistlib, re, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--team-id', help='10-character Apple Development Team ID')
parser.add_argument('--app', help='Existing signed Stride.app path')
args = parser.parse_args()
config = root/'Config.xcconfig'
text = config.read_text()
match = re.search(r'^STRIDE_BUNDLE_IDENTIFIER\s*=\s*(\S+)', text, re.M)
if not match: raise SystemExit('Missing STRIDE_BUNDLE_IDENTIFIER in Config.xcconfig.')
bundle_id = match.group(1)
team = args.team_id
if not team:
    if sys.platform != 'darwin': raise SystemExit('Automatic detection requires your Mac. Or provide --team-id.')
    candidates = [Path(args.app).expanduser()] if args.app else sorted(
        (Path.home()/'Library/Developer/Xcode/DerivedData').glob('Stride-*/Build/Products/Debug-iphoneos/Stride.app'),
        key=lambda p: p.stat().st_mtime, reverse=True)
    found = []
    for app in candidates:
        try:
            info = plistlib.loads((app/'Info.plist').read_bytes())
            if info.get('CFBundleIdentifier') != bundle_id: continue
            profile = app/'embedded.mobileprovision'
            result = subprocess.run(['/usr/bin/security','cms','-D','-i',str(profile)], capture_output=True)
            if result.returncode: continue
            data = plistlib.loads(result.stdout)
            teams = data.get('TeamIdentifier', [])
            if len(teams) != 1: continue
            # Match the account the user requested, not an unrelated cached team.
            name = data.get('TeamName', '')
            if name.casefold() not in ['rodrigo maroni', 'rodrigo maroni (personal team)']: continue
            found.append((teams[0], name, app))
        except (OSError, ValueError, plistlib.InvalidFileException): continue
    if not found:
        raise SystemExit('No matching signed Stride build found for Rodrigo Maroni. Build Stride once using that Team, then rerun, or supply --team-id from its provisioning profile.')
    unique = {item[0] for item in found}
    if len(unique) != 1:
        raise SystemExit('More than one Team ID was found for Rodrigo Maroni. Rerun with --team-id to choose explicitly. No settings changed.')
    team, name, app = found[0]
    print('Detected:', name, '\nFrom:', app)
if not re.fullmatch(r'[A-Z0-9]{10}', team): raise SystemExit('Team ID must be 10 uppercase letters/digits.')
if not (root/'Config.before-signing.xcconfig').exists(): (root/'Config.before-signing.xcconfig').write_text(text)
text = re.sub(r'^DEVELOPMENT_TEAM\s*=.*\n?', '', text, flags=re.M)
text += '\n// Rodrigo Maroni (Personal Team); inherited by phone, Watch and Live Activity.\nDEVELOPMENT_TEAM = '+team+'\n'
config.write_text(text)
print('Configured DEVELOPMENT_TEAM =', team)
print('All three targets inherit this setting. Reopen Xcode if it still shows an old Team.')
print('Xcode must be signed into that Apple Account. Apple still controls provisioning/capability eligibility.')
