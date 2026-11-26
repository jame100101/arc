"""Finite non-coplanar mesh surface crossing probe on frozen sample transforms, not full contact solver."""
import sys,json
import numpy as np
EPS=1e-8
def find_edge_hits(a,b):
 out=np.zeros(len(a),bool)
 v=b[:,1]-b[:,0]; w=b[:,2]-b[:,0]
 for i in (0,1,2):
  ar=a[:,i]; d=a[:,(i+1)%3]-ar
  q=np.cross(d,w)
  det=np.einsum('ij,ij->i',v,q); valid=np.abs(det)>EPS
  inv=np.divide(1,det,out=np.zeros_like(det),where=valid)
  s=ar-b[:,0];u=inv*np.einsum('ij,ij->i',s,q)
  h=np.cross(s,v); z=inv*np.einsum('ij,ij->i',d,h);t=inv*np.einsum('ij,ij->i',w,h)
  out |= valid & (u>EPS) & (z>EPS) & (u+z<1-EPS) & (t>EPS) & (t<1-EPS)
 return out
A=np.array([[[0.,0.,0.],[2,0,0],[0,2,0]]])
B=np.array([[[.5,.5,-1],[.5,.5,1],[1.5,.5,1]]])
assert find_edge_hits(B,A)[0] and not find_edge_hits(B+5,A)[0]
for name in sys.argv[1:]:
 j=json.load(open(name)); meshes=[np.asarray(x['xyz']).reshape(-1,3,3) for x in j['meshes']]; tags=[(x['group'],x['label']) for x in j['meshes']]
 rows=[]
 for fr in j['frames']:
  if not 0<fr['holster_time']<.94:continue
  moved=[]
  for xyz,t in zip(meshes,fr['poses']):
   t=np.asarray(t);w=xyz@t[:9].reshape(3,3)+t[9:]
   low,hi=w.min(1),w.max(1);moved.append((w,low,hi,low.min(0),hi.max(0)))
  pairs=[]
  for i,(pa,aa,az,alo,ahi) in enumerate(moved):
   if tags[i][0]!='body':continue
   for k,(pb,ba,bz,blo,bhi) in enumerate(moved):
    if tags[k][0]!='rifle' or (np.maximum(alo,blo)>np.minimum(ahi,bhi)).any():continue
    pa_idx=np.where(((aa<=bhi)&(az>=blo)).all(1))[0]
    pb_idx=np.where(((ba<=ahi)&(bz>=alo)).all(1))[0]
    if not len(pa_idx) or not len(pb_idx):continue
    n=0
    for sl in range(0,len(pa_idx),128):
     ia=pa_idx[sl:sl+128]
     g,h=np.where(((aa[ia,None]<=bz[pb_idx])&(az[ia,None]>=ba[pb_idx])).all(2))
     if not len(g):continue
     x=pa[ia[g]];y=pb[pb_idx[h]]
     n+=int(np.count_nonzero(find_edge_hits(x,y)|find_edge_hits(y,x)))
    if n:pairs.append([tags[i][1],tags[k][1],n])
  if pairs:rows.append([fr['index'],fr['holster_time'],pairs])
 print(json.dumps(dict(path=name, meshes={g:sum(a==g for a,b in tags) for g in ('body','rifle')}, tags=tags[:12], crossings=rows),ensure_ascii=False))
