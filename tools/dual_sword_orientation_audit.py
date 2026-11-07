#!/usr/bin/env python3
"""Read-only exact consecutive orientation audit. 45 degrees selects review events;
it is not an acceptance waiver. Hidden-weapon events still include visible hand
rotation and original source/body transport, so they require separate judgment.
Requires Python 3 and numpy; inputs are the actual protected/full normal exports.
"""
import json,pathlib,numpy as np,collections,hashlib,argparse
ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument('--protected',required=True,type=pathlib.Path)
ap.add_argument('--normal-temporal',required=True,type=pathlib.Path)
ap.add_argument('--normal-dense',required=True,type=pathlib.Path)
ap.add_argument('--out',required=True,type=pathlib.Path)
args=ap.parse_args();NP=args.protected;TP=args.normal_temporal;DP=args.normal_dense
N=json.load(open(NP));T=json.load(open(TP));D=json.load(open(DP));assert N['bones']==D['bones'];
# This fixture's Tip/Base axis is local +Y. Fail rather than mismeasure a different asset.
for data in [N,D]:
 for side in 'rl':
  markers=data['weapons'][side]['markers'];assert markers['Tip']==[0.0,1.02999997138977,0.0] and markers['Base'][0]==markers['Base'][2]==0.0
names={n:i for i,n in enumerate(D['bones'])};dense={(r['clip'],round(r['time_s'],8)):(i,r) for i,r in enumerate(D['rows'])}
def orth(x):u,_,v=np.linalg.svd(x);return u@v
def angle(a,b):return float(np.degrees(np.arccos(np.clip((np.trace(orth(a)@orth(b).T)-1)/2,-1,1))))
def direction(a,b):return float(np.degrees(np.arccos(np.clip(np.dot(a,b)/(np.linalg.norm(a)*np.linalg.norm(b)),-1,1))))
def xf(a,b):return np.vstack([a[:3]@b[:3],a[3]@b[:3]+b[3]])
def rel(a,b):return np.vstack([a[:3]@np.linalg.inv(b[:3]),(a[3]-b[3])@np.linalg.inv(b[:3])])
def normrow(r,i,kind):
 if kind=='native':
  p=np.array(r['poses']);g=np.array(r['skeleton_render_transform']);src=np.array(r['source_support_poses']);w={s:np.array(r['weapons'][s]['transform']) for s in 'rl'};hands={s:p[names['hand_'+s]] for s in 'rl'};visible={s:r['weapons'][s]['visible'] and max([x['alpha'] for x in r['weapons'][s]['actual_material_alpha']] or [1])>0 for s in 'rl'};didx=i;at=r['time_s'];combo=r['combo_index'];clip=r['clip'];action=r['action'];mode=r.get('current_carry_mode',r['debug']['carry_mode']);active=r['attack_hand']
 else:
  match=dense.get((r['clip'],round(r['time'],8)));didx,dr=match if match else (None,None);p={k:np.array(v) for k,v in r['parts'].items()};g=np.array(dr['skeleton_render_transform'] if dr else r['skeleton_global_transform']);src=np.array(dr['source_support_poses']) if dr else None;w={s:np.array(r[{'r':'right','l':'left'}[s]+'_weapon']) for s in 'rl'};hands={s:p['hand_'+s] for s in 'rl'};visible={s:bool(r['debug'].get({'r':'weapon_visible','l':'off_weapon_visible'}[s])) for s in 'rl'};at=r['time'];combo=r['combo'];clip=r['clip'];action='normal';mode=r['carry_mode'];active=r['debug'].get('attack_hand')
 c=p[names['spine_03']] if kind=='native' else p['spine_03'];return dict(raw=r,row=i,dense_row=didx,clip=clip,time=at,stage=r['stage'],phase=r['phase'],combo=combo,p=r['p'],action=action,mode=mode,active=active,ready=r['public_ready'],G=g,C=xf(c,g),H={s:xf(h,g) for s,h in hands.items()},W={s:xf(x,g) for s,x in w.items()},visible=visible,sourceH={s:xf(src[names['hand_'+s]],g) for s in 'rl'} if src is not None else {},sourceC=xf(src[names['spine_03']],g) if src is not None else None)
results={}
for kind,data,path in [('native',N,NP),('normal',T,TP)]:
 allrows=[normrow(r,i,kind) for i,r in enumerate(data['rows'])];metrics=[];old={};excluded=[]
 for z in allrows:
  q=old.get(z['clip']);old[z['clip']]=z
  if not q:continue
  dt=z['time']-q['time']
  if not 0<dt<.017:excluded.append({'row':z['row'],'clip':z['clip'],'dt':dt});continue
  for s in 'rl':
   w=z['W'][s];pw=q['W'][s];h=z['H'][s];ph=q['H'][s];axis=w[1];pa=pw[1];cb=z['C'][:3];pcb=q['C'][:3];pred=pa@np.linalg.inv(pcb)@cb;hr=rel(w,h);phr=rel(pw,ph);acq=z['raw'].get('acquisition_state',{}).get('hands',{}).get(s,{});pacq=q['raw'].get('acquisition_state',{}).get('hands',{}).get(s,{})
   m={k:z[k] for k in ['row','dense_row','clip','time','stage','phase','combo','p','action','mode','active','ready']};m.update(side=s,dt=dt,previous_row=q['row'],previous_visible=q['visible'][s],visible=z['visible'][s],previous_owner=pacq.get('owner'),owner=acq.get('owner'),last_equip_phase=acq.get('phase'),shaft_direction_deg=direction(axis,pa),weapon_basis_deg=angle(w[:3],pw[:3]),hand_basis_deg=angle(h[:3],ph[:3]),torso_basis_deg=angle(cb,pcb),body_carried_shaft_direction_deg=direction(pred,pa),shaft_after_body_transport_residual_deg=direction(axis,pred),weapon_hand_relative_basis_deg=angle(hr[:3],phr[:3]),weapon_hand_relative_position_m=float(np.linalg.norm(hr[3]-phr[3])),tip_world_step_m=float(np.linalg.norm((w[3]+1.02999997138977*w[1])-(pw[3]+1.02999997138977*pw[1]))),hilt_world_step_m=float(np.linalg.norm(w[3]-pw[3])))
   if z['sourceH'] and q['sourceH']:
    sh=z['sourceH'][s];psh=q['sourceH'][s];spred=pa@np.linalg.inv(psh[:3])@sh[:3];m.update(source_hand_basis_deg=angle(sh[:3],psh[:3]),source_transported_shaft_direction_deg=direction(spred,pa),shaft_after_source_hand_transport_residual_deg=direction(axis,spred))
   m['visibility_class']='continuously_visible' if m['visible'] and m['previous_visible'] else 'first_visible' if m['visible'] else 'hidden_or_disappearing';metrics.append(m)
 hits=[m for m in metrics if m['visibility_class']=='continuously_visible' and max(m['shaft_direction_deg'],m['weapon_basis_deg'],m['hand_basis_deg'])>45];first=[m for m in metrics if m['visibility_class']=='first_visible' and max(m['shaft_direction_deg'],m['weapon_basis_deg'],m['hand_basis_deg'])>45];hidden=[m for m in metrics if m['visibility_class']=='hidden_or_disappearing' and max(m['shaft_direction_deg'],m['weapon_basis_deg'],m['hand_basis_deg'])>45];idx={(m['row'],m['side']):m for m in metrics};hits.sort(key=lambda m:max(m['shaft_direction_deg'],m['weapon_basis_deg'],m['hand_basis_deg']),reverse=True)
 for m in hits:m['neighbors']=[{k:v for k,v in idx[(j,m['side'])].items() if k!='neighbors'} for j in range(m['row']-2,m['row']+3) if (j,m['side']) in idx and idx[(j,m['side'])]['clip']==m['clip']]
 results[kind]={'input_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'actual_updates':len(allrows),'consecutive_hand_pairs':len(metrics),'excluded_nonconsecutive':excluded,'continuously_visible_over45':hits,'first_visible_over45':first,'hidden_or_disappearing_over45':hidden,'max_continuously_visible_shaft_deg':max(m['shaft_direction_deg'] for m in metrics if m['visibility_class']=='continuously_visible'),'all_metrics':metrics}
 print(kind,'visible>',len(hits),'shaft>',sum(m['shaft_direction_deg']>45 for m in hits),'first>',len(first),'hidden>',len(hidden))
 for m in hits:print('EVENT',m['row'],m['dense_row'],m['clip'],m['side'],m['phase'],m['combo'],round(m['p'],3),'shaft',round(m['shaft_direction_deg'],3),'hand',round(m['hand_basis_deg'],3),'bodyres',round(m['shaft_after_body_transport_residual_deg'],3),'sourcehand',round(m.get('source_hand_basis_deg',0),3),'handrel',round(m['weapon_hand_relative_basis_deg'],5))
args.out.parent.mkdir(parents=True,exist_ok=True);args.out.write_text(json.dumps(results,indent=2))
