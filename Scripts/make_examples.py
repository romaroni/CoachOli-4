from pathlib import Path
import io, json, math, struct, wave, zipfile, uuid, warnings
root = Path(__file__).resolve().parents[1]
examples = root/'Examples'
fixtures = root/'Tests/Fixtures'
examples.mkdir(exist_ok=True); fixtures.mkdir(exist_ok=True)
def uid(n): return str(uuid.UUID(int=n))
manifest = {
    'schemaVersion': 1, 'packageType': 'stride.session', 'packageID': uid(1),
    'session': {'id': uid(2), 'title': 'Example import — edit before training',
        'scheduledDate': '2026-12-01T12:00:00-05:00', 'environment': 'outdoor',
        'notes': 'Demonstration package, not a personalized training prescription. Reschedule and edit before use.',
        'blocks': [
            {'id': uid(3), 'title': 'Warm up', 'durationSeconds': 300, 'instruction': 'Start comfortably and settle into your rhythm.', 'audioID': uid(6)},
            {'id': uid(4), 'title': 'Easy run', 'durationSeconds': 1200, 'instruction': 'Run at a comfortable conversational effort.'},
            {'id': uid(5), 'title': 'Cool down', 'durationSeconds': 300, 'instruction': 'Ease off and finish comfortably.', 'audioID': uid(6)}]},
    'audio': [{'id': uid(6), 'name': 'Gentle sample chime (replace with your voice)', 'path': 'audio/cue.wav'}]}
(examples/'session.json').write_text(json.dumps(manifest, indent=2)+'\n')
buf = io.BytesIO()
with wave.open(buf,'wb') as out:
    out.setparams((1,2,16000,0,'NONE','not compressed'))
    out.writeframes(b''.join(struct.pack('<h', int(1200*math.sin(math.pi*i/16000)**2*math.sin(2*math.pi*440*i/16000))) for i in range(16000)))
audio=buf.getvalue()
with zipfile.ZipFile(examples/'stride-example-session.zip','w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('session.json',json.dumps(manifest,indent=2)); z.writestr('audio/cue.wav',audio)
for name,method in [('stored.zip',zipfile.ZIP_STORED),('deflated.zip',zipfile.ZIP_DEFLATED)]:
    with zipfile.ZipFile(fixtures/name,'w',method) as z: z.writestr('session.json',b'{"hello":"stride"}')
with zipfile.ZipFile(fixtures/'traversal.zip','w') as z: z.writestr('../session.json','{}')
with zipfile.ZipFile(fixtures/'symlink.zip','w') as z:
    info=zipfile.ZipInfo('session.json'); info.create_system=3; info.external_attr=0o120777<<16; z.writestr(info,'../../outside')
with warnings.catch_warnings():
    warnings.simplefilter('ignore')
    with zipfile.ZipFile(fixtures/'duplicate.zip','w') as z:
        z.writestr('session.json','{}'); z.writestr('session.json','{}')
data=bytearray((fixtures/'deflated.zip').read_bytes()); offset=data.index(b'PK\x01\x02'); data[offset+16] ^= 1
(fixtures/'bad-crc.zip').write_bytes(data)
print('Generated sample package and stored/deflated/malformed ZIP fixtures.')
