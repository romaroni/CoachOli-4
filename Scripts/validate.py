from pathlib import Path
from copy import deepcopy
import json, re, stat, uuid, zipfile, plistlib, xml.etree.ElementTree as ET
from datetime import datetime
from jsonschema import Draft202012Validator, FormatChecker
root=Path(__file__).resolve().parents[1]
schema=json.loads((root/'Examples/session.schema.json').read_text())
Draft202012Validator.check_schema(schema)
validator=Draft202012Validator(schema, format_checker=FormatChecker())

def safe_path(path):
    return bool(path) and len(path.encode())<=240 and bool(re.fullmatch(r'[A-Za-z0-9._/-]+',path)) and not path.startswith('/') and all(p not in ('','.','..') for p in path.rstrip('/').split('/'))
def validate_manifest(manifest):
    validator.validate(manifest)
    blocks=manifest['session']['blocks']; audio=manifest['audio']
    stamp=manifest['session']['scheduledDate']
    assert re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:Z|[+-][0-9]{2}:[0-9]{2})',stamp)
    datetime.fromisoformat(stamp.replace('Z','+00:00'))
    for raw in [manifest['packageID'],manifest['session']['id']]+[b['id'] for b in blocks]+[a['id'] for a in audio]: uuid.UUID(raw)
    assert len({b['id'] for b in blocks})==len(blocks), 'duplicate interval ID'
    assert len({a['id'] for a in audio})==len(audio), 'duplicate audio ID'
    assert len({a['path'] for a in audio})==len(audio), 'duplicate audio path'
    assert all(safe_path(a['path']) for a in audio), 'unsafe audio path'
    ids={a['id'] for a in audio}
    assert all(b.get('audioID') is None or b['audioID'] in ids for b in blocks), 'missing audio reference'
    assert sum(b.get('durationSeconds',0) for b in blocks)<=86400

def validate_archive(path, semantic=True):
    assert path.stat().st_size<=200_000_000
    with zipfile.ZipFile(path) as archive:
        entries=archive.infolist(); assert 0<len(entries)<=100
        assert len({e.filename for e in entries})==len(entries), 'duplicate path'
        assert sum(e.file_size for e in entries)<=300_000_000
        for e in entries:
            assert safe_path(e.filename), 'unsafe path'
            assert stat.S_IFMT(e.external_attr>>16) in (0,stat.S_IFREG,stat.S_IFDIR), 'symlink/unsupported mode'
            assert not e.flag_bits&1 and e.compress_type in (0,8)
            assert e.file_size<=100_000_000
        assert archive.testzip() is None, 'bad CRC'
        if semantic:
            manifest=json.loads(archive.read('session.json'))
            assert archive.getinfo('session.json').file_size<=256000
            validate_manifest(manifest)
            for item in manifest['audio']: assert archive.read(item['path'])

def must_fail(fn):
    try: fn()
    except Exception: return
    raise AssertionError('invalid input accepted')

review_schema=json.loads((root/'Examples/coach-review.schema.json').read_text())
Draft202012Validator.check_schema(review_schema)
review_validator=Draft202012Validator(review_schema,format_checker=FormatChecker())
review_example=json.loads((root/'Examples/olivia-review-example.json').read_text())
review_validator.validate(review_example)
invalid_review=deepcopy(review_example);invalid_review['packageType']='wrong'
must_fail(lambda:review_validator.validate(invalid_review))
invalid_review=deepcopy(review_example);invalid_review['appFeedback']=[{'title':'Example','details':'Example only','priority':'urgent'}]
must_fail(lambda:review_validator.validate(invalid_review))
print('PASS: coach-review schema/example and invalid report type/priority')

manifest=json.loads((root/'Examples/session.json').read_text())
validate_manifest(manifest)
validate_archive(root/'Examples/stride-example-session.zip')
mutations=[]
x=deepcopy(manifest);x['schemaVersion']=2;mutations.append(x)
x=deepcopy(manifest);x['session']['blocks'][0]['distanceMeters']=100;mutations.append(x)
x=deepcopy(manifest);x['session']['blocks'][0]['audioID']=str(uuid.uuid4());mutations.append(x)
x=deepcopy(manifest);x['audio'][0]['path']='audio/../../bad.wav';mutations.append(x)
x=deepcopy(manifest);x['session']['blocks'][1]['id']=x['session']['blocks'][0]['id'];mutations.append(x)
x=deepcopy(manifest);x['session']['environment']='unknown';mutations.append(x)
x=deepcopy(manifest);x['session']['blocks'][0]['durationSeconds']=-1;mutations.append(x)
x=deepcopy(manifest);x['session']['scheduledDate']='tomorrow';mutations.append(x)
for index, mutation in enumerate(mutations):
    try: must_fail(lambda m=mutation:validate_manifest(m))
    except AssertionError: raise AssertionError(f"Invalid manifest mutation {index} accepted")
for name in ['stored.zip','deflated.zip']:validate_archive(root/'Tests/Fixtures'/name,False)
for name in ['traversal.zip','symlink.zip','duplicate.zip','bad-crc.zip']:
    must_fail(lambda n=name:validate_archive(root/'Tests/Fixtures'/n,False))

# Parse the generated OpenStep plist, rather than just scanning references.
s=(root/'Stride.xcodeproj/project.pbxproj').read_text().split('\n',1)[1]
tokens=re.findall(r'"(?:\\.|[^"\\])*"|[{}();=,]|-?[0-9]+',s)
i=0
def take(expected=None):
    global i
    value=tokens[i];i+=1
    if expected is not None: assert value==expected,(value,expected)
    return value
def value():
    t=take()
    if t=='{':
        result={}
        while tokens[i]!='}':
            key=json.loads(take());take('=');result[key]=value();take(';')
        take('}');return result
    if t=='(':
        result=[]
        while tokens[i]!=')':
            result.append(value())
            if tokens[i]!=')':take(',')
        take(')');return result
    return json.loads(t) if t.startswith('"') else int(t)
project=value();assert i==len(tokens)
objects=project['objects'];assert project['rootObject'] in objects
root_obj=objects[project['rootObject']]
files={}
def walk(group,folder):
    obj=objects[group]
    if obj['isa']=='PBXGroup':
        if obj.get('sourceTree')!='BUILT_PRODUCTS_DIR':folder=folder/obj.get('path','')
        for child in obj.get('children',[]):walk(child,folder)
    elif obj['isa']=='PBXFileReference' and obj.get('sourceTree')!='BUILT_PRODUCTS_DIR':
        path=folder/obj['path'];assert path.exists(),str(path);files[group]=path
walk(root_obj['mainGroup'],root)
target=objects[root_obj['targets'][0]]
source_phase=next(objects[p] for p in target['buildPhases'] if objects[p]['isa']=='PBXSourcesBuildPhase')
built={files[objects[item]['fileRef']] for item in source_phase['files']}
assert built==set((root/'Stride').rglob('*.swift'))
for scheme in (root/'Stride.xcodeproj/xcshareddata/xcschemes').glob('*.xcscheme'):ET.parse(scheme)
info=plistlib.loads((root/'Stride/Info.plist').read_bytes())
assert set(info['UIBackgroundModes'])=={'audio','location'}
assert all(info.get(k) for k in ['NSMotionUsageDescription','NSLocationWhenInUseUsageDescription','NSHealthUpdateUsageDescription'])
assert plistlib.loads((root/'Stride/Stride.entitlements').read_bytes())['com.apple.developer.healthkit']
assert not list((root/'Stride').rglob('*AgentClient*'))
# Paired watchOS target, shared protocol and signed embedding relationship.
watch_target=next(objects[item] for item in root_obj['targets'] if objects[item]['name']=='StrideWatch')
watch_phase=next(objects[item] for item in watch_target['buildPhases'] if objects[item]['isa']=='PBXSourcesBuildPhase')
watch_built={files[objects[item]['fileRef']] for item in watch_phase['files']}
assert watch_built==set((root/'WatchApp').glob('*.swift'))|{root/'Stride/Core/WatchProtocol.swift', root/'Stride/Core/HeartRateTransfer.swift'}
embed=next(objects[item] for item in target['buildPhases'] if objects[item]['isa']=='PBXCopyFilesBuildPhase' and objects[item].get('name')=='Embed Watch Content')
assert embed['dstPath']=='$(CONTENTS_FOLDER_PATH)/Watch' and embed['dstSubfolderSpec']==16
assert objects[embed['files'][0]]['fileRef']==watch_target['productReference']
assert any(objects[item]['target']==next(key for key,value in objects.items() if value is watch_target) for item in target['dependencies'])
for configuration in objects[watch_target['buildConfigurationList']]['buildConfigurations']:
    settings=objects[configuration]['buildSettings']
    assert settings['PRODUCT_BUNDLE_IDENTIFIER']=='$(STRIDE_BUNDLE_IDENTIFIER).watchkitapp'
    assert settings['SDKROOT']=='watchos'
for configuration in objects[target['buildConfigurationList']]['buildConfigurations']:
    assert objects[configuration]['buildSettings']['PRODUCT_BUNDLE_IDENTIFIER']=='$(STRIDE_BUNDLE_IDENTIFIER)'
watch_info=plistlib.loads((root/'WatchApp/Info.plist').read_bytes())
assert watch_info['WKCompanionAppBundleIdentifier']=='$(STRIDE_BUNDLE_IDENTIFIER)'
assert watch_info['WKRunsIndependentlyOfCompanionApp'] is False
assert info['CFBundleVersion']==watch_info['CFBundleVersion']
assert 'DESIGN PREVIEW' not in (root/'WatchApp/StrideWatchApp.swift').read_text()
print(f'PASS: functional Watch target, {len(watch_built)} Watch sources, shared protocol, embedding, bundle IDs and matching versions')
print('PASS: example JSON Schema and self-contained sample ZIP')
print(f'PASS: {len(mutations)} invalid manifest cases rejected by contract validation')
print('PASS: stored/deflated fixtures; traversal, symlink, duplicate and CRC fixtures rejected')
print(f'PASS: parsed Xcode project, {len(built)} source files, scheme XML and required capabilities')
print('NOTE: these are Python artifact/contract checks, not execution of the Swift implementation.')

# Metadata must be visible in Xcode and resolve equally for both targets.
release_pairs = set()
for native_target in (target, watch_target):
    for configuration in objects[native_target['buildConfigurationList']]['buildConfigurations']:
        settings = objects[configuration]['buildSettings']
        assert settings['INFOPLIST_KEY_CFBundleDisplayName'] == 'Coach Oli'
        assert settings['MARKETING_VERSION'] and settings['CURRENT_PROJECT_VERSION'].isdigit()
        release_pairs.add((settings['MARKETING_VERSION'], settings['CURRENT_PROJECT_VERSION']))
assert len(release_pairs) == 1
assert info['CFBundleShortVersionString'] == watch_info['CFBundleShortVersionString'] == '$(MARKETING_VERSION)'
assert info['CFBundleVersion'] == '$(CURRENT_PROJECT_VERSION)'
assert info['LSApplicationCategoryType'] == 'public.app-category.healthcare-fitness'
print('PASS: populated display name/category and synchronized phone/Watch version/build settings')

plan_schema = json.loads((root/'Examples/plan.schema.json').read_text())
Draft202012Validator.check_schema(plan_schema)
plan_validator = Draft202012Validator(plan_schema, format_checker=FormatChecker())
example_session = deepcopy(json.loads((root/'Examples/session.json').read_text())['session'])
example_session['plannedStartTime'] = '08:20'
example_session['blocks'][0]['activity'] = 'run'
example_plan = {'schemaVersion': 1, 'goal': None, 'sessions': [example_session]}
plan_validator.validate(example_plan)
for invalid_time in ['24:00', '08:60', '8:20', '08:20:00']:
    invalid = deepcopy(example_plan)
    invalid['sessions'][0]['plannedStartTime'] = invalid_time
    assert list(plan_validator.iter_errors(invalid)), invalid_time
invalid = deepcopy(example_plan)
invalid['sessions'][0]['blocks'][0]['activity'] = 'sprint'
assert list(plan_validator.iter_errors(invalid))
source = (root/'Stride/Core/PlanSchema.swift').read_text()
embedded_plan_schema = json.loads(source.split('#"""\n', 1)[1].split('\n"""#', 1)[0])
assert embedded_plan_schema == plan_schema
print('PASS: plan schema, optional planned time/activity, invalid time/activity rejection and embedded contract parity')

widget_target=next(value for value in objects.values() if value.get('isa')=='PBXNativeTarget' and value.get('name')=='StrideLiveActivity')
assert widget_target['productType']=='com.apple.product-type.app-extension'
widget_source_phase=next(objects[item] for item in widget_target['buildPhases'] if objects[item]['isa']=='PBXSourcesBuildPhase')
widget_built={files[objects[item]['fileRef']] for item in widget_source_phase['files']}
assert widget_built=={root/'LiveActivity/StrideLiveActivity.swift',root/'Stride/Services/RunActivityAttributes.swift'}
widget_embed=next(objects[item] for item in target['buildPhases'] if objects[item].get('name')=='Embed App Extensions')
assert widget_embed['dstSubfolderSpec']==13
assert objects[widget_embed['files'][0]]['fileRef']==widget_target['productReference']
assert 'CodeSignOnCopy' in objects[widget_embed['files'][0]]['settings']['ATTRIBUTES']
assert any(objects[item]['target']==next(key for key,value in objects.items() if value is widget_target) for item in target['dependencies'])
for config in objects[widget_target['buildConfigurationList']]['buildConfigurations']:
    settings=objects[config]['buildSettings']
    assert settings['PRODUCT_BUNDLE_IDENTIFIER']=='$(STRIDE_BUNDLE_IDENTIFIER).liveactivity'
    assert settings['APPLICATION_EXTENSION_API_ONLY']=='YES'
    assert (settings['MARKETING_VERSION'],settings['CURRENT_PROJECT_VERSION']) in release_pairs
assert info['NSSupportsLiveActivities'] is True
assert 'stride' in info['CFBundleURLTypes'][0]['CFBundleURLSchemes']
widget_info=plistlib.loads((root/'LiveActivity/Info.plist').read_bytes())
assert widget_info['NSExtension']['NSExtensionPointIdentifier']=='com.apple.widgetkit-extension'
assert widget_info['CFBundleShortVersionString']==info['CFBundleShortVersionString']
assert widget_info['CFBundleVersion']==info['CFBundleVersion']
print('PASS: embedded Live Activity target, shared attributes, extension signing/version metadata, capability and deep link')

watch_entitlements=plistlib.loads((root/'WatchApp/StrideWatch.entitlements').read_bytes())
assert watch_entitlements['com.apple.developer.healthkit'] is True
assert watch_info['WKBackgroundModes']==['workout-processing']
assert watch_info['NSHealthShareUsageDescription'] and watch_info['NSHealthUpdateUsageDescription']
for config in objects[watch_target['buildConfigurationList']]['buildConfigurations']:
    assert objects[config]['buildSettings']['CODE_SIGN_ENTITLEMENTS']=='WatchApp/StrideWatch.entitlements'
monitor=(root/'WatchApp/WatchHeartRateMonitor.swift').read_text()
assert 'discardWorkout()' in monitor and 'finishWorkout()' not in monitor
assert 'mostRecentQuantity()' in monitor
assert 'sessionProgress: runner.state == .idle ? nil : runner.sessionProgress' in (root/'Stride/Services/PhoneWatchLink.swift').read_text()
print('PASS: Watch sensor HealthKit configuration, actual sample source, discard-only workout, shared progress snapshot')

assert info['UIUserInterfaceStyle'] == 'Dark'
assert info['CFBundleDisplayName'] == watch_info['CFBundleDisplayName'] == 'Coach Oli'
message_schema=json.loads((root/'Examples/coach-message.schema.json').read_text())
Draft202012Validator.check_schema(message_schema)
message_validator=Draft202012Validator(message_schema,format_checker=FormatChecker())
message_example=json.loads((root/'Examples/coach-message.json').read_text())
message_validator.validate(message_example)
with zipfile.ZipFile(root/'Examples/stride-example-coach-message.zip') as z:
    message_validator.validate(json.loads(z.read('message.json')))
for key,value in [('kind','made-up'),('moment','remote-image'),('title','')]:
    invalid=deepcopy(message_example);invalid['message'][key]=value
    assert list(message_validator.iter_errors(invalid))
invalid=deepcopy(message_example);invalid['message']['kind']='recap'
assert list(message_validator.iter_errors(invalid))
updated=deepcopy(json.loads((root/'Examples/session.json').read_text()))
updated['session']['blocks'][0]['phase']='warmup'
validator.validate(updated)
updated['session']['briefingAudio']=updated['audio'][0]['path'] if updated['audio'] else None
validator.validate(updated)
for asset in ['MomentDeparture','MomentNextStation','MomentRecovery','MomentClimb','CoachOliviaAvatar']:
    folder=root/'Stride/Assets.xcassets'/(asset+'.imageset')
    data=json.loads((folder/'Contents.json').read_text())
    assert all((folder/x['filename']).is_file() for x in data['images'])
assert 'DEVELOPMENT_TEAM = VX97R2LJGS' in (root/'Config.xcconfig').read_text()
print('PASS: dark-only branding, optional phase/briefing compatibility, coach-message schema/example/rejections, Moment assets and preserved Team ID')

# Dec-5 copy/asset pass: artifact checks, not Swift execution.
legacy = ['OliviaAvatar','OliviaCelebration','OliviaEncouraging','OliviaFocused','OliviaOutdoor','OliviaPortrait','OliviaRecovery','OliviaTreadmill','OliviaWelcome']
for folder in ['Stride/Assets.xcassets','WatchApp/Assets.xcassets']:
    for name in legacy: assert not (root/folder/(name+'.imageset')).exists()
phone_source='\n'.join(p.read_text() for p in (root/'Stride').rglob('*.swift'))
watch_source=(root/'WatchApp/StrideWatchApp.swift').read_text()
for banned in ['You showed up.', 'One run closer.', 'Your voice. Your rhythm.', 'Ready when you are']:
    assert banned not in phone_source and banned not in watch_source, banned
assert 'struct OliviaHero' not in phone_source and 'OliviaExpression' not in phone_source
run_source=(root/'Stride/UI/RunScreen.swift').read_text()
active=run_source[run_source.index('private var activeViewport'):run_source.index('private var nextLine')]
assert active.count('ProgressView(value:') == 1 and 'intervalFraction' not in run_source
assert 'CoachMomentArtwork(kind: .climb)' not in run_source
assert 'CoachFinishArtwork()' in run_source and 'CoachCopyRotation.headline(record)' in run_source
assert '.navigationTitle("Coach Oli")' not in watch_source and 'currentBPM(at: now)' in watch_source
assert 'message.moment == .climb && message.kind != .milestone' in (root/'Stride/UI/CoachMomentViews.swift').read_text()
slot=json.loads((root/'Stride/Assets.xcassets/MomentFinish.imageset/Contents.json').read_text())
assert not any(image.get('filename') for image in slot['images']), 'Finish photograph is not supplied in this release'
assert 'Save run' in run_source and run_source.index('Button("Save run")') < run_source.index('Button("Discard run", role: .destructive) { confirmingDiscard')
print('PASS: legacy deletion, banned-copy removal, single progress bar, Watch header/HR, reserved finish slot, Save/Discard order')

hr_source=(root/'Stride/Services/WorkoutService.swift').read_text()
assert 'read: [heartRate]' in hr_source
assert 'predicateForObjects(from: workout)' in hr_source
assert 'coach.health.lastDiagnostic' in hr_source
assert 'record.resolvedHeartRateStatus' in (root/'Stride/Core/TrainingMetrics.swift').read_text()
assert 'var heartRateStatus: HeartRateStatus? = nil' in (root/'Stride/Core/Models.swift').read_text()
assert 'HeartRateSettingsSection()' in (root/'Stride/UI/SettingsAndOliviaViews.swift').read_text()
assert 'runner.state != .idle || requesting' in (root/'Stride/UI/SettingsAndOliviaViews.swift').read_text()
assert 'HealthKit does not expose read authorization status' in hr_source
print('PASS: HR read request, saved-workout-linked query, optional reason export, private diagnostics and idle-only access action')

# HR stream source/artifact integration checks (not device or Swift execution).
transfer=(root/'Stride/Core/HeartRateTransfer.swift').read_text()
assert 'samples.count <= 100' in transfer and 'dates.contains(sample.date)' in transfer
assert 'date >= start && date < end' in transfer
assert 'date.timeIntervalSince1970' in transfer and 'prefix(20000)' in transfer
outbox=(root/'WatchApp/WatchHeartRateOutbox.swift').read_text()
assert 'transferUserInfo(packet)' in outbox and 'heart-rate-outbox.json' in outbox
assert 'completeFileProtectionUntilFirstUserAuthentication' in outbox
monitor=(root/'WatchApp/WatchHeartRateMonitor.swift').read_text()
assert 'RunHeartRateSample(id: UUID(), date: date, bpm: value)' in monitor
assert 'self.lastMeasurementDate != date' in monitor
phone_link=(root/'Stride/Services/PhoneWatchLink.swift').read_text()
assert 'runID = runner.heartRateRunID' in phone_link
assert '$0.id == batch.runID && $0.sessionID == batch.sessionID' in phone_link
assert 'didReceiveUserInfo' in phone_link and 'didReceiveMessage message:' in phone_link
runner_source=(root/'Stride/Services/SessionRunner.swift').read_text()
assert 'summary?.id ?? recordIdentity' in runner_source
assert 'closeHeartRateWindow(at: pausedAt)' in runner_source
assert 'heartRateSamples: record.heartRateSamples ?? []' in runner_source
metrics_source=(root/'Stride/Core/TrainingMetrics.swift').read_text()
assert 'coachingRecord.heartRateSamples = nil' in metrics_source
assert 'heartRateSampleCount' in metrics_source
assert 'source.disableCollection' in hr_source and 'builder.add(samples) { success, error in' in hr_source
assert 'HKStatisticsQuery' in hr_source and 'abs(average - expectedAverage) <= 1' in hr_source
assert root/'Stride/Core/HeartRateTransfer.swift' in watch_built
print('PASS: timestamp-series transport wiring, protected outbox, stable run IDs, duplicate/window guards, export count and Health comparison wiring')

assert 'CheckedContinuation<Void, Error>' in hr_source
assert 'else if success { continuation.resume(returning: ()) }' in hr_source
assert 'try await builder.add(samples)' not in hr_source
assert 'Task { [self] in' in monitor and 'Task { @MainActor [weak self] in' in monitor
print('PASS: explicit HealthKit completion-handler bridge and Watch task capture lists')

# Apple Health recovery/history artifact integration (not native Health execution).
health_import=(root/'Stride/Services/HealthHistoryImporter.swift').read_text()
assert 'requestAuthorization(toShare: [], read: [workout, heart, distance])' in health_import
assert 'Calendar.current.startOfDay(for: since)' in health_import
assert 'predicateForWorkouts(with: .running)' in health_import and 'predicateForWorkouts(with: .walking)' in health_import
assert 'predicateForObjects(from: workout)' in health_import
for forbidden in ['health.save(', 'health.delete(', 'health.add(']: assert forbidden not in health_import
assert 'HKMetadataKeyWasUserEntered' in health_import
health_ui=(root/'Stride/UI/HealthHistoryViews.swift').read_text()
assert 'Set<UUID>()' in health_ui and '!duplicate($0) && !overlap($0)' in health_ui
assert 'runner.state != .idle' in health_ui and '.onDisappear { operation?.cancel() }' in health_ui
assert 'History and insights' in health_ui
assert 'var healthWorkouts: [HealthWorkoutRecord]? = nil' in (root/'Stride/Core/Models.swift').read_text()
assert 'healthWorkoutID = workout.savedWorkoutID' in runner_source
assert 'ExportKey("healthWorkouts")' in metrics_source
assert 'ExportKey("healthHistoryNotes")' in (root/'Stride/Core/CoachReview.swift').read_text()
assert 'healthWorkouts: data.healthWorkouts ?? []' in (root/'Stride/Services/AppStore.swift').read_text()
assert 'recover your history' in info['NSHealthShareUsageDescription']
print('PASS: read-only Health import, whole-day range, workout-scoped HR, source/manual flags, preview/dedup/cancel wiring and separate history exports')
