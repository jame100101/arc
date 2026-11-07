#!/usr/bin/env python3
"""Retain absolute flags with source/torso/world context. Not a speed-cap acceptance test."""
import json,pathlib,argparse,hashlib,numpy as np,collections
ap=argparse.ArgumentParser();ap.add_argument('input');ap.add_argument('--out',required=True);a=ap.parse_args();D=json.load(open(a.input));names=D['bones'];N={n:i for i,n in enumerate(names)};nonarm=[i for i,n in enumerate(names) if not n.startswith(('clavicle','upperarm','lowerarm','hand','thumb','index','middle','ring','pinky'))]
def unit(a):return a/max(np.linalg.norm(a),1e-12)
def angle(a,b):
 u,_,v=np.linalg.svd(a);a=u@v;u,_,v=np.linalg.svd(b);b=u@v
 return float(np.rad2deg(np.arccos(np.clip((np.trace(a@b.T)-1)/2,-1,1))))
def rel(a,b):return np.vstack((a[:3]@np.linalg.inv(b[:3]),(a[3]-b[3])@np.linalg.inv(b[:3])))
def xf(a,b):return np.vstack((a[:3]@b[:3],a[3]@b[:3]+b[3]))
frames=[];edges=[];flags=[];old={};source=[];basis_errors=[]
for i,r in enumerate(D['rows']):
 group=r['clip'];G=np.array(r.get('skeleton_render_transform',r.get('skeleton_global_transform',D['skeleton_global_transform'])));P=np.array(r['poses']);B=np.array(r.get('source_support_poses',[]));C=P[N['spine_03']];cw=xf(C,G)
 if len(B):source.append({'row':i,'clip':group,'stage':r['stage'],'nonarm_max_matrix_delta':float(np.abs(P[nonarm]-B[nonarm]).max()),'all_bones_max_matrix_delta':float(np.abs(P-B).max())})
 for s in 'rl':
  H=P[N['hand_'+s]];E=P[N['lowerarm_'+s]];S=P[N['upperarm_'+s]];W=np.array(r['weapons'][s]['transform']);hw=xf(H,G);ew=xf(E,G);sw=xf(S,G);ww=xf(W,G);wr=r['weapons'][s];idx=P[N['index_01_'+s]][3]-H[3];pink=P[N['pinky_01_'+s]][3]-H[3];across=unit(idx-pink);distal=unit((idx+pink)/2-across*np.dot((idx+pink)/2,across));dorsal=unit(np.cross(distal,across))*(-1 if s=='l' else 1);arm=unit(H[3]-E[3]);acq=r.get('acquisition_state',{});hand=acq.get('hands',{}).get(s,{})
  x={'row':i,'clip':group,'side':s,'stage':r['stage'],'phase':r['phase'],'combo':r['combo_index'],'p':r['p'],'time_s':r['time_s'],'ready':r.get('public_ready'),'visible':wr['visible'],'alpha_min':min([x['alpha'] for x in wr.get('actual_material_alpha',[])] or [1]),'owner':hand.get('owner'),'hand_phase':hand.get('phase'),'mode':acq.get('mode'),'palm_error_m':r.get('contacts',{}).get(s,{}).get('actual_palm_to_hilt_error_m'),'wrist_side_bend_deg':float(np.rad2deg(np.arctan2(np.dot(arm,across),np.dot(arm,distal)))),'wrist_flex_extension_deg':float(np.rad2deg(np.arctan2(np.dot(arm,dorsal),np.dot(arm,distal))))}
  for label,T in [('hand',H),('weapon',W)]:
   if not np.isfinite(T).all() or abs(np.linalg.det(T[:3])-1)>1e-4 or np.max(np.abs(T[:3]@T[:3].T-np.eye(3)))>1e-4:basis_errors.append({'row':i,'side':s,'part':label})
  Q=old.get((group,s));vec=np.zeros(3)
  if Q is not None:
   dt=r['time_s']-Q['r']['time_s'];x['dt']=dt
   # Episode/gait boundaries are not consecutive motion.
   if 0<dt<.017:
    pred=((Q['H'][3]-Q['S'][3])@np.linalg.inv(Q['C'][:3]))@cw[:3]+sw[3];vec=hw[3]-Q['hw'][3]
    x.update(wrist_local_step_m=float(np.linalg.norm(H[3]-Q['H'][3])),wrist_world_step_m=float(np.linalg.norm(vec)),elbow_world_step_m=float(np.linalg.norm(ew[3]-Q['ew'][3])),shoulder_world_step_m=float(np.linalg.norm(sw[3]-Q['sw'][3])),chest_relative_step_m=float(np.linalg.norm((H[3]-S[3])@np.linalg.inv(C[:3])-(Q['H'][3]-Q['S'][3])@np.linalg.inv(Q['C'][:3]))),body_carried_component_m=float(np.linalg.norm(pred-Q['hw'][3])),authored_residual_m=float(np.linalg.norm(hw[3]-pred)),wrist_local_rotation_deg=angle(H[:3],Q['H'][:3]),wrist_world_rotation_deg=angle(hw[:3],Q['hw'][:3]),torso_world_rotation_deg=angle(cw[:3],Q['cw'][:3]),hilt_world_step_m=float(np.linalg.norm(ww[3]-Q['ww'][3])),hilt_hand_relative_step_m=float(np.linalg.norm(rel(W,H)[3]-rel(Q['W'],Q['H'])[3])),hilt_hand_relative_rotation_deg=angle(rel(W,H)[:3],rel(Q['W'],Q['H'])[:3]),velocity_delta_m_per_frame=float(np.linalg.norm(vec-Q['vec'])))
    if len(B) and len(Q['B']):
     h=xf(B[N['hand_'+s]],G);qh=xf(Q['B'][N['hand_'+s]],Q['G']);x['source_wrist_world_step_m']=float(np.linalg.norm(h[3]-qh[3]));x['source_wrist_world_rotation_deg']=angle(h[:3],qh[:3]);x['source_current_wrist_error_m']=float(np.linalg.norm(h[3]-hw[3]))
    passive=s!=r['attack_hand'];inspect=r['stage']!='chain' or (passive and r['combo_index']>0 and (r['phase']=='windup' or (r['phase']=='attack' and r['p']<=.8)))
    if inspect and (x['wrist_world_step_m']>.075 or x['wrist_local_step_m']>.075 or x['elbow_world_step_m']>.075 or x['wrist_world_rotation_deg']>25):flags.append(x)
    changes={k:[Q['x'].get(k),x.get(k)] for k in ['ready','visible','owner','mode','hand_phase'] if Q['x'].get(k)!=x.get(k)}
    if changes:edges.append({'row':i,'side':s,'changes':changes,'metrics':x})
  old[(group,s)]={'H':H,'E':E,'S':S,'C':C,'W':W,'G':G,'B':B,'hw':hw,'ew':ew,'sw':sw,'cw':cw,'ww':ww,'vec':vec,'x':x,'r':r};frames.append(x)
result={'input_sha256':hashlib.sha256(pathlib.Path(a.input).read_bytes()).hexdigest(),'rows':len(D['rows']),'method':__doc__,'absolute_budgets':{'position_m':.075,'rotation_deg':25},'frames':frames,'flags':flags,'edges':edges,'source_comparison':source,'nonarm_bones':[names[i] for i in nonarm],'basis_errors':basis_errors};pathlib.Path(a.out).write_text(json.dumps(result,indent=2));print('CONTEXT',len(D['rows']),'flags',len(flags),'edges',len(edges),'basis',len(basis_errors));print('ready edges',[(e['row'],e['side'],e['changes']['ready']) for e in edges if 'ready'in e['changes']]);print('max',max((x.get('wrist_world_step_m',0),x['row'],x['side']) for x in frames))
