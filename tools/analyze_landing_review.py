"""Analyze post-draw 30 FPS landing probes; no third-party Python packages."""
import json
import math
import sys
from pathlib import Path

root = Path(sys.argv[1] if len(sys.argv) > 1 else 'artifacts/landing-review')
results = {}
for hz in (30, 60, 120):
    rates = {}
    for version in ('before', 'after'):
        rows = json.loads((root / version / str(hz) / 'landing.json').read_text())
        values = []
        for i in range(1, len(rows) - 1):
            p = [row['bones']['pelvis'] for row in rows[i - 1:i + 2]]
            values.append((math.sqrt(sum((p[2][j] - 2*p[1][j] + p[0][j])**2 for j in range(3))), i))
        # Vault floor after the obstacle is flat y=0; these calibrated sole
        # proxies are not a claim about all vertices of the skinned mesh.
        sole = min(row['bones'][bone][1] - height
                   for i, row in enumerate(rows) if i > 30 and row['state'] == 'GROUND'
                   for bone, height in [('foot_l', .093), ('foot_r', .093), ('ball_l', .024), ('ball_r', .024)])
        rates[version] = {'whole_window_peak_m': max(values)[0],
                          'landing_peak_m': max(v for v, i in values if i >= 33),
                          'minimum_sole_proxy_m': sole}
    assert rates['after']['landing_peak_m'] < .10, (hz, rates)
    assert rates['after']['minimum_sole_proxy_m'] > -.001, (hz, rates)
    assert rates['after']['whole_window_peak_m'] <= rates['before']['whole_window_peak_m'] + .0001
    results[str(hz)] = rates
print(json.dumps({'render_hz': 30, 'physics_rates': results, 'checks_passed': 9}, indent=2))
