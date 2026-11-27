"""Vertex-in-authored-box diagnostic for the default human skin on Training AccessSteps."""
import json,sys
from pathlib import Path
import numpy as np
r=Path(sys.argv[1]); m=json.load(open(r/'witness-skin.json'))
V=np.array(m['vertices']); I=np.array(m['bones'],int).reshape(len(V),-1); W=np.array(m['weights']).reshape(I.shape)
B=np.array(m['binds']); names=np.array(m['names']); bone_ids=np.array(m['ids'])[I]
assert np.allclose(W.sum(1),1,atol=5e-4) and np.all(bone_ids[W>0]>=0)
select_l=((W*np.isin(names[bone_ids],['foot_l','ball_l'])).sum(1)>.5)
select_r=((W*np.isin(names[bone_ids],['foot_r','ball_r'])).sum(1)>.5)
print('outer skin vertices',select_l.sum(),select_r.sum())
S=np.array([np.einsum('ni,nij->nj',V,B[I[:,k],:3])+B[I[:,k],3] for k in range(I.shape[1])])
steps=[([4,0,-.5*(i+1)],[6.8,.25*(i+1),-.5*i]) for i in range(6)]
steps.append(([4,0,-9],[11,1.5,-3]))
journal=json.load(open(r/'witness.json'))
report=[]
for e in sorted(r.glob('witness-pose-*.json')):
 d=json.load(open(e));t=np.array(d['poses']);x=np.array(d['xf']);Q=np.zeros_like(V)
 for k in range(I.shape[1]):
  mat=t[bone_ids[:,k]];Q+=(np.einsum('ni,nij->nj',S[k],mat[:,:3])+mat[:,3])*W[:,k,None]
 Q=Q@x[:3]+x[3]
 inset=np.maximum.reduce([np.minimum(Q-np.array(a),np.array(b)-Q).min(1) for a,b in steps])
 # Evaluate sampled vertices per foot. Inset is measured within each authored box, not a continuous mesh collision or union depth.
 f=int(e.stem.rsplit('-',1)[1]); section=journal['rows'][f]['section']
 fl,fr=[inset[i] for i in (select_l,select_r)]
 report.append((f,section,float(max(fl.max(),0)),float(max(fr.max(),0)),int((fl>.01).sum()),int((fr>.01).sum())))
for section in ('up','down'):
 for k in (2,3):
  sel=sorted((p for p in report if p[1]==section),key=lambda e:e[k],reverse=True)
  print('worst',section,k,sel[:5])
(r/'skin-report.json').write_text(json.dumps(report))
