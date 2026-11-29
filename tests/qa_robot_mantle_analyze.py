"""Visible rigid-shell verification for the 1.5 m Training route. Pass a run whose shots/ contains final-pose dumps."""
from pathlib import Path
import sys,json
from itertools import product
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from arm_clearance_analyze import crossings,control
control()
lo=np.array([4,0,-9.])
hi=np.array([11,1.5,-3.])
corners=np.array(list(product(*zip(lo,hi))))
box=corners[np.array([[0,2,3],[0,3,1],[4,5,7],[4,7,6],[0,1,5],[0,5,4],[2,6,7],[2,7,3],[0,4,6],[0,6,2],[1,3,7],[1,7,5]])]
d=Path(sys.argv[1])/'shots'
g=json.loads((d/'geometry.json').read_text())
groups={}
m=[]
for i,p in enumerate(g['parts']):
 b=p['bone']
 if b == 'Head': k='head'
 elif b=='neck_01': k='neck'
 elif b.startswith('lowerarm_'): k='arm_'+b[-1]
 else:
  assert b.endswith(('_r','_l')),b
  k='hand_'+b[-1]
 groups.setdefault(k,[]).append(i)
 faces=[]
 for s in p['surfaces']:
  assert s['primitive']==3
  v=np.array(s['vertices'])
  t=np.array(s['indices'] or list(range(len(v)))).reshape(-1,3)
  faces.append(v[t])
 m.append(np.concatenate(faces))
assert set(groups)=={'head','neck','arm_l','arm_r','hand_l','hand_r'}
paths=sorted(d.glob('pose-*.json'))
rows=[]
for path in paths:
 r=json.loads(path.read_text())
 mat=np.array(r['xforms'])
 assert len(mat)==len(m) and r['shell_model_delta_max']<1e-6
 chunks=[mesh @ t[:3] + t[3] for mesh,t in zip(m,mat)]
 x={k:np.concatenate([chunks[j] for j in ids]) for k,ids in groups.items()}
 y={}
 for side in ['l','r']:
  for kind in ['hand','arm']:
   A=x[kind+'_'+side]
   ag=kind+'_'+side
   for group in ['head','neck']:
    y[ag+'/'+group]=crossings(A,x[group])
   p=A.reshape(-1,3)
   depth=np.minimum(p-lo,hi-p).min(1)
   y[ag+'/ledge']=crossings(A,box)
   y[ag+'/ledge_vertex_max_mm']=max(0.,depth.max())*1000
 for side in 'lr':
  vertices=x['hand_'+side].reshape(-1,3)
  on_top=(vertices[:,0]>=lo[0])&(vertices[:,0]<=hi[0])&(vertices[:,2]>=lo[2])&(vertices[:,2]<=hi[2])
  y['hand_'+side+'_top_gap_mm']=(float((vertices[on_top,1].min()-hi[1])*1000) if on_top.any() else None)
 y['left_wrist_to_goal_mm']=np.linalg.norm(np.array(r['left_wrist'])-np.array(r['plant_target']))*1000
 rows.append(dict(offset=r['offset'],state=r['state'],plant=r['plant'],contact=r['contact'],core=r['core'],**y))
assert [r['offset'] for r in rows]==list(range(71)),[r['offset'] for r in rows]
out=dict(samples=len(rows),shell_parts=g['all_parts'],visible_measured_parts=len(m),group_triangles={k:sum(len(m[j]) for j in ids) for k,ids in groups.items()},max_transform_delta=max(json.loads(p.read_text())['shell_model_delta_max'] for p in paths),rows=rows)
(d/'shell-report.json').write_text(json.dumps(out,indent=2))
print({k:v for k,v in out.items() if k!='rows'})
# Correlated baseline support windows for this calibrated route, independent of
# candidate target/hand_contact (the latter encodes the old wrist design).
if '--require-contact' in sys.argv[2:]:
 for side, window, limit in [('l', range(18,36), 15.), ('r', range(18,26), 11.)]:
  vals=[rows[i]['hand_'+side+'_top_gap_mm'] for i in window]
  assert all(v is not None and 0. <= v <= limit for v in vals), (side, vals)
 assert not any(v for row in rows for k,v in row.items() if '/' in k), 'rigid surfaces still intersect'
for k in rows[0]:
 if '/' in k: print(k,'n nonzero',sum(r[k]>1e-7 for r in rows),'max',round(max(r[k] for r in rows),6),'at',[r['offset'] for r in rows if r[k]==max(s[k] for s in rows)][:10])
