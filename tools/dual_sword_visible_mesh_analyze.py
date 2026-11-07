#!/usr/bin/env python3
"""Actual visible full meshes, unchanged crossing predicate, strict own cuffs.
Only an actually hidden weapon node is omitted. Every partial-alpha mesh remains.
"""
import argparse,pathlib,sys,json,hashlib,collections,time,numpy as np
ap=argparse.ArgumentParser();ap.add_argument('input');ap.add_argument('--project',required=True);ap.add_argument('--out',required=True);ap.add_argument('--clip');ap.add_argument('--start',type=int,default=0);ap.add_argument('--end',type=int);a=ap.parse_args();P=pathlib.Path(a.project);sys.path.insert(0,str(P/'tools'))
import dual_sword_clearance_analyze as q
q.geometry_controls();D=json.load(open(a.input));assert D['sources_unchanged_during_export'];assert D['source_sha256_at_start']==D['source_sha256_at_end'];FX=q.Fixture(D);out={'input_sha256':hashlib.sha256(pathlib.Path(a.input).read_bytes()).hexdigest(),'predicate_sha256':hashlib.sha256(pathlib.Path(q.q.__file__).read_bytes()).hexdigest(),'analyzer_sha256':hashlib.sha256(pathlib.Path(q.__file__).read_bytes()).hexdigest(),'script_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'rows':0,'tested_pairs':0,'contacts':[],'strict':[],'grips':[],'getter_errors':[],'floor_min':None,'partial_alpha_frames':[],'hidden_sword_frames':[],'visibility_method':__doc__};start=time.time()
for i in range(a.start,min(len(D['rows']),a.end or len(D['rows']))):
 r=D['rows'][i]
 if a.clip and r['clip']!=a.clip:continue
 out['rows']+=1;o,_=FX.objects(r)
 for s in 'rl':
  wr=r['weapons'][s]
  if not wr['visible']:
   out['hidden_sword_frames'].append({'row':i,'side':s})
   for k in list(o):
    if k.startswith('weapon_'+s):del o[k]
   continue
  av=wr.get('actual_material_alpha',[])
  if any(0<x['alpha']<1 for x in av):out['partial_alpha_frames'].append({'row':i,'side':s,'min_alpha':min(x['alpha'] for x in av),'max_alpha':max(x['alpha'] for x in av)})
  g=q.q.crossings(o['weapon_'+s+':own_grip'],o['body:hand_'+s]);outer=q.q.crossings(o['weapon_'+s+':outside_grip'],o['body:hand_'+s]);out['grips'].append({'row':i,'side':s,'own_hilt_contacts':g,'outside_hilt_contacts':outer,'public_ready':r.get('public_ready'),'palm_error_m':r.get('contacts',{}).get(s,{}).get('actual_palm_to_hilt_error_m')})
  G=np.array(r.get('skeleton_render_transform',r.get('skeleton_global_transform',D['skeleton_global_transform'])))
  y=float(q.q.transform(o['weapon_'+s],G)[:,:,1].min())
  if out['floor_min'] is None or y<out['floor_min']['world_y_m']:out['floor_min']={'row':i,'side':s,'world_y_m':y}
  for marker,key in [('Base','getter_base_world'),('Tip','getter_tip_world')]:
   actual=q.q.transform(np.array(wr['markers_skeleton_space'][marker]),np.array(r.get('skeleton_global_transform',D['skeleton_global_transform'])));err=float(np.linalg.norm(actual-wr[key]))
   if err>1e-5:out['getter_errors'].append({'row':i,'side':s,'marker':marker,'error_m':err})
 checks=list(q.checks(o,r))+[('glove_'+s+':lowerarm_'+s,'body:lowerarm_'+s,'rigid_body_armor_crossing') for s in 'rl']
 for x,y,c in checks:
  if x not in o or y not in o:continue
  out['tested_pairs']+=1;n=q.q.crossings(o[x],o[y])
  if n:
   contact={'row':i,'pair':x+' / '+y,'category':c,'crossing_triangle_pairs':n};out['contacts'].append(contact)
   if c in ['remote_or_rigid_crossing','rigid_body_armor_crossing','adjacent_wrist_armor_review']:out['strict'].append(contact)
 if out['rows']%30==0:print('MESH',i,out['rows'],round(time.time()-start,1),'strict',len(out['strict']),flush=True)
out['elapsed_s']=time.time()-start;out['actual_visible_hilt_missing']=[g for g in out['grips'] if not g['own_hilt_contacts']];out['outside_grip_contacts']=[g for g in out['grips'] if g['outside_hilt_contacts']];pathlib.Path(a.out).write_text(json.dumps(out,indent=2));print('DONE',out['rows'],out['tested_pairs'],'strict',len(out['strict']),'missinggrip',len(out['actual_visible_hilt_missing']),'outside',len(out['outside_grip_contacts']),'getters',len(out['getter_errors']),flush=True)
