#!/usr/bin/env python3
"""Actual own-hilt skin contact and per-hand mount-to-hand ownership proof.
No predicate or contact exemption changes; replayed frame matrices are measured.
"""
import argparse,json,pathlib,sys,hashlib,collections
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import dual_sword_clearance_analyze as d

def relative(a,b):
 a=np.asarray(a);b=np.asarray(b)
 return np.vstack((a[:3]@np.linalg.inv(b[:3]),(a[3]-b[3])@np.linalg.inv(b[:3])))
def angle(a,b):
 u,_,v=np.linalg.svd(a[:3]);a=u@v;u,_,v=np.linalg.svd(b[:3]);b=u@v
 return float(np.degrees(np.arccos(np.clip((np.trace(b@a.T)-1)/2,-1,1))))
def main():
 ap=argparse.ArgumentParser();ap.add_argument('snapshots');ap.add_argument('--out',required=True);ap.add_argument('--stage-prefix',default='');args=ap.parse_args()
 data=json.load(open(args.snapshots));fx=d.Fixture(data);groups=collections.defaultdict(list);failures=[]
 selected=[(i,r) for i,r in enumerate(data['rows']) if (r.get('acquisition_state',{}).get('mode')=='draw' or r.get('stage')=='draw') and r.get('stage','').startswith(args.stage_prefix)]
 for i,row in selected:
  objects,_=fx.objects(row)
  for side in 'rl':
   state=row['acquisition_state'];h=state['hands'][side];weapon=np.asarray(row['weapons'][side]['transform']);mount=np.asarray(h['mount']);hand=np.asarray(row['poses'][data['bones'].index('hand_'+side)])
   mounted=relative(weapon,mount);contact=d.q.crossings(objects['weapon_'+side+':own_grip'],objects['body:hand_'+side]);grip=relative(weapon,hand)
   event={'row':i,'frame':row['step'],'time':state['evaluation_time_s'],'phase':h['phase'],'owner':h['owner'],'public_ready':row.get('public_ready'),'mount_position_delta_m':float(np.linalg.norm(mounted[3])),'mount_basis_component_delta':float(np.max(abs(mounted[:3]-np.eye(3)))),'actual_own_hilt_contact':contact,'palm_error_m':h['palm_error_m'],'axis_error_rad':h['axis_error_rad'],'fingers_closed':h['fingers_closed'],'grasp_aligned':h['grasp_aligned'],'hand_relative_weapon':grip.tolist()}
   groups[(row['clip'],side)].append(event)
 results=[]
 for (clip,side),events in groups.items():
  first_contact=next((e for e in events if e['actual_own_hilt_contact']),None);departure=next((e for e in events if e['owner']=='hand'),None)
  if not first_contact or not departure or first_contact['frame']>=departure['frame']:failures.append({'clip':clip,'side':side,'error':'No actual hilt contact before hand ownership'})
  mounted=[e for e in events if e['owner']=='mount'];owned=[e for e in events if e['owner']=='hand'];prior=next((e for e in reversed(events) if departure and e['frame']<departure['frame']),None)
  if prior and not (prior['actual_own_hilt_contact'] and prior['fingers_closed'] and prior['grasp_aligned']):failures.append({'clip':clip,'side':side,'error':'Transfer before confirmed closed actual grasp'})
  for e in mounted:
   if e['mount_position_delta_m']>1e-4 or e['mount_basis_component_delta']>1e-5:failures.append({'clip':clip,'side':side,'row':e['row'],'error':'Weapon departed reported mount before ownership'})
  for e in owned:
   if not e['actual_own_hilt_contact'] or e['palm_error_m']>.003:failures.append({'clip':clip,'side':side,'row':e['row'],'error':'Hand-owned weapon missing actual hilt contact or alignment'})
  position=[];rotation=[]
  for a,b in zip(owned,owned[1:]):
   A=np.asarray(a['hand_relative_weapon']);B=np.asarray(b['hand_relative_weapon']);position.append(float(np.linalg.norm(A[3]-B[3])));rotation.append(angle(A,B))
  results.append({'clip':clip,'side':side,'first_actual_contact':first_contact,'first_hand_owner':departure,'contact_lead_frames':departure['frame']-first_contact['frame'] if first_contact and departure else None,'mounted_frames':len(mounted),'hand_owned_frames':len(owned),'max_mount_position_error_m':max((e['mount_position_delta_m'] for e in mounted),default=0),'max_hand_relative_position_step_m':max(position,default=0),'max_hand_relative_rotation_step_deg':max(rotation,default=0),'events':events})
 out={'source_sha256':data['source_sha256_at_start'],'snapshot_sha256':hashlib.sha256(pathlib.Path(args.snapshots).read_bytes()).hexdigest(),'predicate':'Unchanged noncoplanar triangle crossing; same-side narrow actual textured hilt surfaces only','note':'Surface contact alone is not ownership or natural anatomy. Metadata, actual alignment, temporal continuity, strict full geometry and native review remain independent requirements.','selected_poses':len(selected),'stage_prefix':args.stage_prefix,'failures':failures,'sides':results}
 pathlib.Path(args.out).write_text(json.dumps(out,indent=2));print('GRASP_PROOF',len(selected),'poses',len(failures),'failures')
 for r in results:print(r['clip'],r['side'],'contact_lead',r['contact_lead_frames'],'relative_position_m',r['max_hand_relative_position_step_m'])
 return bool(failures)
if __name__=='__main__':raise SystemExit(main())
