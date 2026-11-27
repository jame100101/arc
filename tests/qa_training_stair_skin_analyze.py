"""Vertex-in-authored-box diagnostic for the default human skin on Training AccessSteps."""
import json,sys,itertools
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
# Partition the authored solid at every box plane. Faces between two
# occupied cells are not exposed and must not clip penetration depth.
boxes=np.array(steps)
planes=[sorted(set(boxes[:,:,axis].flat)) for axis in range(3)]
shape=[len(p)-1 for p in planes]
solid=set()
for c in itertools.product(*(range(n) for n in shape)):
 mid=np.array([(p[j]+p[j+1])/2 for p,j in zip(planes,c)])
 if np.any(np.all((boxes[:,0]<=mid)&(mid<=boxes[:,1]),axis=1)):
  solid.add(c)
faces=[]
for c in solid:
 lo=np.array([p[j] for p,j in zip(planes,c)])
 hi=np.array([p[j+1] for p,j in zip(planes,c)])
 for axis in range(3):
  for side in (-1,1):
   adj=list(c);adj[axis]+=side
   if tuple(adj) in solid: continue
   a,b=lo.copy(),hi.copy()
   if side<0: b[axis]=a[axis]
   else: a[axis]=b[axis]
   faces.append((a,b))
assert faces
def exposed_inset(points):
 inside=np.any(np.all((boxes[None,:,0]<=points[:,None])&(points[:,None]<=boxes[None,:,1]),axis=2),axis=1)
 inp=points[inside]
 result=np.zeros(len(points))
 result[inside]=np.sqrt(np.minimum.reduce([np.square(np.maximum(np.maximum(a-inp,inp-b),0)).sum(1) for a,b in faces]))
 return result
# Shared riser below tread is internal; actual riser above tread is exposed.
probes=np.array([[5.4,.2,-.5],[5.4,.2,-.501],[5.4,.3,-.5],[5.4,.3,-.499],[4,.2,-.7],[5.4,1.4,-3],[6.8,1.4,-3],[7,1.4,-3.5]])
assert np.allclose(exposed_inset(probes),[.05,(.05**2+.001**2)**.5,0,0,0,.1,0,.1])
journal=json.load(open(r/'witness.json'))
report=[]
for e in sorted(r.glob('witness-pose-*.json')):
 d=json.load(open(e));t=np.array(d['poses']);x=np.array(d['xf']);Q=np.zeros_like(V)
 for k in range(I.shape[1]):
  mat=t[bone_ids[:,k]];Q+=(np.einsum('ni,nij->nj',S[k],mat[:,:3])+mat[:,3])*W[:,k,None]
 Q=Q@x[:3]+x[3]
 inset=exposed_inset(Q)
 f=int(e.stem.rsplit('-',1)[1]); section=journal['rows'][f]['section']
 fl,fr=[inset[i] for i in (select_l,select_r)]
 report.append((f,section,float(max(fl.max(),0)),float(max(fr.max(),0)),int((fl>.01).sum()),int((fr>.01).sum())))
for section in ('up','down'):
 for k in (2,3):
  sel=sorted((p for p in report if p[1]==section),key=lambda e:e[k],reverse=True)
  print('worst',section,k,sel[:5])
(r/'skin-exposed-report.json').write_text(json.dumps(report))
