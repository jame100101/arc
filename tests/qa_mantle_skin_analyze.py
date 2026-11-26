"""Offline vertex skinning and strict noncoplanar triangle intersection."""
import argparse,json,pathlib,sys
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent.parent/'tools'))
from arm_clearance_analyze import crossings,control
control()
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('directory',type=pathlib.Path)
parser.add_argument('--visual-timeline',type=pathlib.Path)
args=parser.parse_args()
d=args.directory
g=json.load(open(d/'geometry.json')); names=g['bones']
baseline={}
if args.visual_timeline:
 visual=json.loads(args.visual_timeline.read_text())
 baseline={r['frame']:r for r in visual['frames']}
parts={}; banks=[]
for mi,m in enumerate(g['meshes']):
 assert m['blend_shape_count']==0
 bp=np.array(m['bind_pose']); ids=np.array(m['bindings'],int)
 for si,s in enumerate(m['surfaces']):
  if m['name']!='SuperHero_Male' or s['slot']!=0: continue
  v=np.array(s['vertices']); b=np.array(s['bones'],int).reshape(len(v),-1); w=np.array(s['weights']).reshape(b.shape)
  assert np.allclose(w.sum(1),1,atol=5e-4) and np.all(ids[b[w>0]]>=0)
  tri=np.array(s['indices']).reshape(-1,3)
  local=np.array([np.einsum('ni,nij->nj',v,bp[b[:,k],:3])+bp[b[:,k],3] for k in range(b.shape[1])])
  inf={}
  sg={'head':['Head'],'neck':['neck_01'],'arm_l':['lowerarm_l'],'arm_r':['lowerarm_r'],'hand_l':['hand_l'],'hand_r':['hand_r']}
  for side in ['l','r']:
   sg['hand_'+side]+= [n for n in names if n.endswith('_'+side) and n.startswith(('index','middle','ring','thumb','pinky'))]
  for key,region in sg.items():
   inf[key]=(w*np.isin(ids[b],[names.index(x) for x in region])).sum(1)[tri].mean(1)
  banks.append((local,ids[b],w,tri,inf,mi,si))
assert len(banks)==1
records=[]
last=None
for f in sorted(d.glob('pose-*.json')):
 r=json.loads(f.read_text());P=np.array(r['poses']); xf=np.array(r['final_xform'])
 if baseline:
  pre=baseline[r['tick']+1]
  assert abs(r['head_left']-pre['left_head'])<1e-7,(r['tick'],r['head_left'],pre['left_head'])
 rec={'time':(r['offset']+1)/60,'offset':r['offset'],'head_left_m':r['head_left']}
 local,bi,w,tri,inf,mi,si=banks[0]
 vv=np.zeros((len(w),3))
 for k in range(w.shape[1]):
  mat=P[bi[:,k]]
  vv+=(np.einsum('ni,nij->nj',local[k],mat[:,:3])+mat[:,3])*w[:,k,None]
 if r['mesh_freeze_data']:
  baked=np.array(r['mesh_freeze_data'][mi][si])
  assert baked.shape==vv.shape
  if last and last[0]+1==r['offset']:
   # skeleton_updated runs before RenderingServer receives skin matrices. Its
   # built-in bake observes the previous completed skeleton update.
   delta=np.linalg.norm(baked-last[1],axis=1)
   rec['previous_pose_bake_max_m']=float(delta.max())
   assert rec['previous_pose_bake_max_m']<0.0002,rec
 last=(r['offset'],vv)
 vv=vv @ xf[:3]+xf[3]
 # Box is the actual authored Training platform: x=[4,11], y=[0,1.5], z=[-9,-3].
 left=vv[np.unique(tri[inf['hand_l']>.5])]
 interior=np.minimum(left-np.array([4,0,-9]),np.array([11,1.5,-3])-left).min(1)
 rec['platform_l_inset_max_m']=float(max(0.,interior.max()))
 rec['platform_l_vertices_gt_2mm']=int(np.sum(interior>0.002))
 for cutoff in [.4,.5,.7]:
  filter={k:k0>cutoff for k,k0 in inf.items()}
  for v1 in ['hand_l','hand_r','arm_l','arm_r']:
   for v2 in ['head','neck']:
    idx=tri[filter[v1]];ind=tri[filter[v2]]
    rec[f'{v1}.{v2}.{cutoff}']=crossings(vv[idx],vv[ind])
 records.append(rec)
out={'samples':len(records),'mesh':'SuperHero_Male/0 (actual skin, not eyebrows, eyes or clothing)','vertices':len(w),'tris':len(tri),'groups_05':{k:int((v>.5).sum()) for k,v in inf.items()},'records':records}
print(out['samples'],out['groups_05'])
for r in records:
 print(r['time'], {k:v for k,v in r.items() if ('.' in k or k.startswith('platform')) and v}, r.get('previous_pose_bake_max_m'))
(d/'surface-report.json').write_text(json.dumps(out,indent=2))
