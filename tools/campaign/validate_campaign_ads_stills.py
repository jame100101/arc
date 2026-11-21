import hashlib
import json
import struct
import sys
from pathlib import Path

out = Path(sys.argv[1])
pixels = sys.argv[2] == 'pixels'
proof = json.loads((out / 'route.json').read_text())
assert not proof['failures'], proof['failures']
assert proof['requested_pixels'] is pixels
assert len(proof['steps']) >= 20 and all(it['pass'] for it in proof['steps'])
phases = ('ads',)
for phase in phases:
    metrics = proof['samples'][phase + "_posture"]
    assert 74 <= metrics['active_samples'] <= 80
    assert set(metrics['skeleton_local_maxima']) == {"pelvis", "spine_03", "Head", "foot_l", "foot_r"}
parts = ('01-hold', '02-raise', '03-behind', '04-release')
assert [(m['phase'], m['part']) for m in proof['stills']] == [(ph, pt) for ph in phases for pt in parts]
assert [m['frame'] for m in proof['stills']] == sorted(set(m['frame'] for m in proof['stills']))
assert all(m['rendered'] is (pixels and m['part'] in ('03-behind', '04-release')) and m['visible'] for m in proof['stills'])
files = {p.name for p in out.glob('*.png')}
if pixels:
    assert files == {'ads-03-behind.png', 'ads-04-release.png'}
else:
    assert not files
digests = {}
for m in proof['stills']:
    assert bool(m['back']) == (m['part'] == '04-release')
    assert bool(m['equipped']) == (m['part'] != '04-release')
    if m['part'] == '02-raise':
        assert m['active'] and 0.57 <= m['t'] <= 0.61
    if m['part'] == '03-behind':
        assert m['active'] and 0.78 <= m['t'] <= 0.82 and m['z'] < -0.18
    if m['rendered']:
        assert m['file'] == f"{m['phase']}-{m['part']}.png" and m['file'] in files
        payload = (out / m['file']).read_bytes()
        assert len(payload) > 5000 and payload[:8] == b'\x89PNG\r\n\x1a\n'
        assert payload[12:16] == b'IHDR' and struct.unpack('>II', payload[16:24]) == (1280, 720)
        digests[m['file']] = hashlib.sha256(payload).hexdigest()
if pixels:
    assert len(set(digests.values())) == 2, digests
    (out / 'SHA256SUMS.stills').write_text(''.join(f'{d}  {p}\n' for p, d in digests.items()))
print(f"STOW_PROOF_OK|{'NATIVE_STILLS' if pixels else 'TRACE_ONLY'}|{len(proof['steps'])} checks|4 ADS states; native only behind and release")
