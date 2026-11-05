#!/usr/bin/env python3
"""Compare every sampled final-rendered pose in same-input Godot captures.
No smoothing, frame interpolation or motion alteration is applied to evidence.
Second positional differences are a jerk indicator, not penetration distances.
"""
import argparse, collections, json, math
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('before');p.add_argument('after');p.add_argument('output');a=p.parse_args()
def grouped(path):
    result=collections.defaultdict(list)
    for frame in json.loads(Path(path).read_text())['samples']: result[frame['take']].append(frame)
    return result
def metrics(rows, bone):
    positions=[r['camera'] if bone=='camera' else r['bones'][bone] for r in rows]
    d=[math.sqrt(sum((positions[i+1][j]-2*positions[i][j]+positions[i-1][j])**2 for j in range(3))) for i in range(1,len(positions)-1)]
    maximum=max(d)
    return {'max_second_difference_m':maximum,'peak_frame':d.index(maximum)+1}
before,after=grouped(a.before),grouped(a.after)
report={'input':'Same scripted Input.action inputs, not a human playtest','renderer':'Godot 4.6.3 OpenGL llvmpipe; 30 FPS offline capture, 60 Hz physics','metric':'Magnitude of x[n+1]-2*x[n]+x[n-1], meters, all frames, not an actual displacement or mesh-penetration distance','takes':{}}
for name,rows in before.items():
    dst=after[name]
    assert len(rows)==len(dst),(name,len(rows),len(dst))
    r={'frames':len(rows),'before_states':dict(collections.Counter(x['state'] for x in rows)),'after_states':dict(collections.Counter(x['state'] for x in dst)),'metrics':{}}
    for bone in ['camera','pelvis','Head','hand_l','hand_r','foot_l','foot_r','calf_l','calf_r']:
        b,c=metrics(rows,bone),metrics(dst,bone)
        r['metrics'][bone]={'before':b,'after':c,'change_percent':100*(c['max_second_difference_m']/b['max_second_difference_m']-1)}
    report['takes'][name]=r
Path(a.output).write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
for name,r in report['takes'].items():
    print(name, ' / '.join('%s %.1f -> %.1f cm' % (bone,r['metrics'][bone]['before']['max_second_difference_m']*100,r['metrics'][bone]['after']['max_second_difference_m']*100) for bone in ['pelvis','hand_r','camera']))
