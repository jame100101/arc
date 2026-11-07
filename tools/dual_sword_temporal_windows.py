#!/usr/bin/env python3
"""Preserve absolute failures and inspect neighboring torso-relative motion.
Usage: temporal.json acquisition_gate.json output_directory
"""
import json,pathlib,numpy as np,sys,collections
t=json.load(open(sys.argv[1]));gate=json.load(open(sys.argv[2]));out=pathlib.Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True);rows=t['rows']
byclip={clip:{r['clip_frame']:r for r in rows if r['clip']==clip} for clip in sorted({r['clip'] for r in rows})}
def transform(r,part):return np.asarray(r[part] if part.endswith('weapon') else r['parts'][part],float)
def angle(a,b):
 u,_,v=np.linalg.svd(a[:3]);a=u@v;u,_,v=np.linalg.svd(b[:3]);b=u@v
 return float(np.rad2deg(np.arccos(np.clip((np.trace(b@a.T)-1)/2,-1,1))))
def local(point,ref):return (point-ref[3])@np.linalg.inv(ref[:3])
def point_in_world(point,ref):return point@ref[:3]+ref[3]
def event(clip,center,part,radius=8):
 data=byclip[clip];side='r' if part.endswith('_r') or part.startswith('right') else 'l';records=[]
 for i in range(center-radius,center+radius+1):
  if i-2 not in data or i not in data:continue
  prev,row=data[i-1],data[i];A=transform(prev,part);B=transform(row,part);v=B[3]-A[3];older=data[i-2];pv=A[3]-transform(older,part)[3]
  chestA=transform(prev,'spine_03');chestB=transform(row,'spine_03');shoulderA=transform(prev,'upperarm_'+side);shoulderB=transform(row,'upperarm_'+side)
  body_carried=point_in_world(local(A[3],chestA),chestB);torso_delta=body_carried-A[3];arm_delta=B[3]-body_carried
  turn=float(np.rad2deg(np.arccos(np.clip(np.dot(v,pv)/max(np.linalg.norm(v)*np.linalg.norm(pv),1e-12),-1,1))))
  records.append({'frame':i,'phase':row['phase'],'p':row['p'],'world_step_cm':float(np.linalg.norm(v)*100),'speed_m_s':float(np.linalg.norm(v)*60),'step_rotation_deg':angle(A,B),'velocity_turn_deg':turn,'velocity_difference_cm_per_frame':float(np.linalg.norm(v-pv)*100),'shoulder_step_cm':float(np.linalg.norm(shoulderB[3]-shoulderA[3])*100),'shoulder_relative_step_cm':float(np.linalg.norm((B[3]-shoulderB[3])-(A[3]-shoulderA[3]))*100),'chest_frame_step_cm':float(np.linalg.norm(local(B[3],chestB)-local(A[3],chestA))*100),'torso_carried_component_cm':float(np.linalg.norm(torso_delta)*100),'residual_arm_component_cm':float(np.linalg.norm(arm_delta)*100),'torso_rotation_deg':angle(chestA,chestB),'position':B[3].tolist(),'world_step_vector':v.tolist(),'torso_carried_vector':torso_delta.tolist(),'residual_arm_vector':arm_delta.tolist()})
 return {'clip':clip,'center':center,'part':part,'records':records}
events=[]
for kind,peak in gate['peaks'].items():
 if kind.endswith('_step_m'):
  part=kind.split('|')[1].removesuffix('_step_m');events.append(event(peak['clip'],peak['clip_frame'],part))
result={'helper_sha256':t['source_sha256_at_start']['scripts/player/melee_dual_sword_pose.gd'],'threshold_failures_retained':gate['temporal_failures'],'events':events,'decomposition_note':'world_step_vector equals torso_carried_vector plus residual_arm_vector. Norms do not add. Chest-frame subtraction includes both torso translation and rotation; shoulder-relative subtraction removes shoulder translation only.'}
(out/'temporal_windows.json').write_text(json.dumps(result,indent=2))
for e in events:
 print('\nEVENT',e['clip'],e['center'],e['part']);print('frame world_cm relative_chest_cm shoulder_cm relative_shoulder_cm rotation_deg velocity_delta_cm turn_deg')
 for r in e['records']:print(r['frame'],*[round(r[k],3) for k in ['world_step_cm','chest_frame_step_cm','shoulder_step_cm','shoulder_relative_step_cm','step_rotation_deg','velocity_difference_cm_per_frame','velocity_turn_deg']])
print('\nFAILURE_GROUPS',dict(collections.Counter((r['clip'],r['kind'].split('|')[0]) for r in gate['temporal_failures'])))
