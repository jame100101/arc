#!/usr/bin/env python3
"""Exact non-coplanar triangle crossings for final-pose armor and LBS body arms.
No bounding-box overlap is reported as penetration. Shared body joints aren't tested
against the body itself. Open armor surfaces mean containment cannot be proven.
"""
import argparse,json,collections,time,gzip
import numpy as np
from scipy.spatial import cKDTree

def transform(v,t): return v @ t[:3] + t[3]
def crossings(a,b):
    # AABB broad phase, exact two-way segment/triangle narrow phase.
    if not len(a) or not len(b):return 0
    if np.any(a.max((0,1))<b.min((0,1))) or np.any(b.max((0,1))<a.min((0,1))):return 0
    alo,ahi=a.min(1),a.max(1);blo,bhi=b.min(1),b.max(1)
    amask=np.all(alo<=bhi.max(0)+1e-8,axis=1)&np.all(ahi>=blo.min(0)-1e-8,axis=1)
    bmask=np.all(blo<=ahi.max(0)+1e-8,axis=1)&np.all(bhi>=alo.min(0)-1e-8,axis=1)
    a=a[amask];b=b[bmask]
    if not len(a) or not len(b):return 0
    alo,ahi=a.min(1),a.max(1);blo,bhi=b.min(1),b.max(1)
    if len(a)*len(b)>20000:
      ac=(alo+ahi)*.5;bc=(blo+bhi)*.5
      ar=np.linalg.norm(ahi-alo,axis=1)*.5;br=np.linalg.norm(bhi-blo,axis=1)*.5
      neighbors=cKDTree(bc).query_ball_point(ac,ar+br.max()+1e-8)
      lens=np.array([len(x) for x in neighbors]);ia=np.repeat(np.arange(len(a)),lens)
      if not len(ia):return 0
      ib=np.concatenate(neighbors).astype(int)
      keep=np.all(alo[ia]<=bhi[ib]+1e-8,axis=1)&np.all(ahi[ia]>=blo[ib]-1e-8,axis=1)
      ia,ib=ia[keep],ib[keep]
    else:
      ia,ib=np.where(np.all(alo[:,None]<=bhi[None]+1e-8,axis=2)&np.all(ahi[:,None]>=blo[None]-1e-8,axis=2))
    if not len(ia):return 0
    aa,bb=a[ia],b[ib]
    hit=np.zeros(len(ia),bool)
    for edge,tri in [(aa,bb),(bb,aa)]:
      e1=tri[:,1]-tri[:,0];e2=tri[:,2]-tri[:,0]
      for i in range(3):
        start=edge[:,i];delta=edge[:,(i+1)%3]-start
        h=np.cross(delta,e2);det=np.einsum('ij,ij->i',e1,h)
        valid=np.abs(det)>1e-10
        inv=np.divide(1,det,out=np.zeros_like(det),where=valid)
        s=start-tri[:,0];u=np.einsum('ij,ij->i',s,h)*inv
        q=np.cross(s,e1);v=np.einsum('ij,ij->i',delta,q)*inv
        t=np.einsum('ij,ij->i',e2,q)*inv
        hit|=valid&(u>1e-7)&(v>1e-7)&(u+v<1-1e-7)&(t>1e-7)&(t<1-1e-7)
    return int(hit.sum())

def clip_y(triangles, boundary, keep_above):
    result=[]
    for triangle in triangles:
      poly=list(triangle);clipped=[]
      for i,a in enumerate(poly):
        b=poly[(i+1)%len(poly)];ina=(a[1]>=boundary) if keep_above else (a[1]<=boundary);inb=(b[1]>=boundary) if keep_above else (b[1]<=boundary)
        if ina:clipped.append(a)
        if ina!=inb:clipped.append(a+(b-a)*((boundary-a[1])/(b[1]-a[1])))
      for i in range(1,len(clipped)-1):result.append([clipped[0],clipped[i],clipped[i+1]])
    return np.array(result).reshape(-1,3,3)

def grip_intervals(data,kind,two):
    """Only +/-8cm at actual grip markers. Keep a gap between separated hands.
    Legacy exports use the original fixed bands, preserving old report semantics.
    """
    markers=data.get('weapon_markers',{}).get(kind)
    if markers is None:return [(-.21,.08)] if two else [(-.08,.08)]
    intervals=[]
    for name in (['GripRight','GripLeft'] if two else ['GripRight']):
      v=markers[name];assert abs(v[0])<1e-9 and abs(v[2])<1e-9,'Grip clipping requires markers on the weapon Y axis'
      intervals.append((float(v[1])-.08,float(v[1])+.08))
    merged=[]
    for low,high in sorted(intervals):
      if merged and low<=merged[-1][1]:merged[-1]=(merged[-1][0],max(high,merged[-1][1]))
      else:merged.append((low,high))
    return merged

def weapon_outside_grips(triangles,data,kind,two):
    if kind=='spear':return clip_y(triangles,.90,True)
    result=triangles
    for low,high in grip_intervals(data,kind,two):
      result=np.concatenate([clip_y(result,low,False),clip_y(result,high,True)])
    return result

def actionable_contact(pair_name, detail):
    # Explicit, narrow garment interfaces. Never waive rigid armor/limb crossings.
    return not (pair_name.endswith(' / chest') and pair_name.startswith(('shoulder_','body:upperarm','body:torso')) and detail.get('rigid_torso_crossings',0)==0)

def control():
    a=np.array([[[-1.,-1,0],[1,-1,0],[0,1,0]]]);b=np.array([[[0.,0,-1],[0,0,1],[.5,.5,1]]])
    assert crossings(a,b)>0,'synthetic crossing must fail'
    assert crossings(a,b+np.array([0,0,4]))==0,'separated triangles must pass'

def main():
    p=argparse.ArgumentParser();p.add_argument('input');p.add_argument('--out',default='/tmp/arm_clearance_report.json');p.add_argument('--stride',type=int,default=1);p.add_argument('--clips',default='');p.add_argument('--sequences',default='');p.add_argument('--max-progress',type=float,default=1.0);p.add_argument('--strict',action='store_true');p.add_argument('--strict-rigid',action='store_true');p.add_argument('--extended',action='store_true');args=p.parse_args()
    control();d=json.load(gzip.open(args.input,'rt') if args.input.endswith('.gz') else open(args.input));names=d['bones'];armor=[]
    if args.clips:d['rows']=[r for r in d['rows'] if r['clip'] in args.clips.split(',')]
    if args.sequences:d['rows']=[r for r in d['rows'] if r.get('sequence',0) in [int(x) for x in args.sequences.split(',')]]
    d['rows']=[r for r in d['rows'] if r['p']<=args.max_progress]
    counts=collections.Counter()
    for m in d['armor']:
      index=counts[m['label']];counts[m['label']]+=1
      strap=('shoulder_strap' if index in [3,10] else ('side_band' if index in [5,6,12,13] else 'rigid')) if m['label']=='chest:spine_03' else 'rigid'
      armor.append((m['label'],m['bone'],np.array(m['vertices']).reshape(-1,3,3),strap))
    skins=[]
    for m in d['skin']:
      v=np.array(m['vertices']);bones=np.array(m['bones']).reshape(len(v),-1);w=np.array(m['weights']).reshape(bones.shape)
      binds=m['bindings'];bindids=np.array([x['bone'] for x in binds]);bp=np.array([x['pose'] for x in binds]);inds=np.array(m['indices']).reshape(-1,3)
      if not len(inds):inds=np.arange(len(v)).reshape(-1,3)
      subsets={}
      for side in ['l','r']:
       for part in ['upperarm','lowerarm','hand']:
        chosen=[i for i,n in enumerate(names) if n==part+'_'+side or (part=='hand' and n.endswith('_'+side) and any(n.startswith(x) for x in ['thumb','index','middle','ring','pinky']))]
        mask=(w*np.isin(bindids[bones],chosen)).sum(1)
        select=inds[mask[inds].mean(1)>.5]
        if len(select):subsets['body:'+part+'_'+side]=select
      torso_bones=[i for i,n in enumerate(names) if n in ['pelvis','spine_01','spine_02','spine_03','neck_01','clavicle_l','clavicle_r']]
      torso_weight=(w*np.isin(bindids[bones],torso_bones)).sum(1)
      torso_triangles=inds[torso_weight[inds].mean(1)>.5]
      if len(torso_triangles):subsets['body:torso']=torso_triangles
      head_weight=(w*(bindids[bones]==names.index('Head'))).sum(1)
      head_triangles=inds[head_weight[inds].mean(1)>.5]
      if len(head_triangles):subsets['body:head']=head_triangles
      local=np.zeros((len(v),bones.shape[1],3))
      for j in range(bones.shape[1]):local[:,j]=np.einsum('ni,nij->nj',v,bp[bones[:,j],:3])+bp[bones[:,j],3]
      hand_bones=[i for i,n in enumerate(names) if n.startswith(('hand_','thumb_','index_','middle_','ring_','pinky_'))]
      hand_weight=(w*np.isin(bindids[bones],hand_bones)).sum(1)
      nonhand=inds[hand_weight[inds].mean(1)<=.5]
      skins.append((local,bones,w,bindids,subsets,nonhand))
    weapons={}
    for kind,parts in d.get('weapons',{}).items():
      full=np.concatenate([np.array(x['vertices']).reshape(-1,3,3) for x in parts])
      weapons[kind]=full
    weapon_trimmed={}
    for kind,full in weapons.items():
      for two in [False,True]:
       weapon_trimmed[(kind,two)]=weapon_outside_grips(full,d,kind,two)
    groups={};failures=[];start=time.time();tested=0
    for ri,row in enumerate(d['rows'][::args.stride]):
      poses=np.array(row['poses']);objects=collections.defaultdict(list);chest=[];chest_rigid=[];chest_straps=[];chest_bands=[];nonhand_mesh=[]
      for label,bone,v,strap in armor:
       vv=transform(v,poses[bone]);(chest if label.startswith('chest:') else objects[label]).append(vv)
       if label.startswith('chest:'):(chest_straps if strap=='shoulder_strap' else (chest_bands if strap=='side_band' else chest_rigid)).append(vv)
      chest=np.concatenate(chest);chest_rigid=np.concatenate(chest_rigid);chest_straps=np.concatenate(chest_straps);chest_bands=np.concatenate(chest_bands)
      for local,bones,w,bindids,subsets,nonhand in skins:
       vv=np.zeros((len(local),3))
       for j in range(bones.shape[1]):
        t=poses[bindids[bones[:,j]]]
        vv+=(np.einsum('ni,nij->nj',local[:,j],t[:,:3])+t[:,3])*w[:,j,None]
       for label,ids in subsets.items():objects[label].append(vv[ids])
       nonhand_mesh.append(vv[nonhand])
      key=f"{row['clip']}|{row['kind']}|{'2h' if row['two'] else '1h'}|{row['phase']}"
      group=groups.setdefault(key,{'samples':0,'failing_samples':0,'pairs':{}});group['samples']+=1;bad=False
      objects={label:np.concatenate(tris) for label,tris in objects.items()}
      checks=[(label+' / chest',triangles,chest) for label,triangles in objects.items() if label.startswith(('shoulder_','glove_','body:'))]
      if args.extended:
       if 'body:torso' in objects:
        for label,triangles in objects.items():
         if label.startswith(('body:upperarm','body:lowerarm','body:hand','glove_')):checks.append((label+' / body:torso',triangles,objects['body:torso']))
       for target_slot in ['helmet','belt','legs','boots','body:head']:
        target_parts=[v for k,v in objects.items() if k.startswith(target_slot+':') or k==target_slot]
        if target_parts:
         target_mesh=np.concatenate(target_parts)
         for label,triangles in objects.items():
          if label.startswith(('body:upperarm','body:lowerarm','body:hand','glove_')):checks.append((label+' / '+target_slot,triangles,target_mesh))
       for a,b in [('body:lowerarm_l' ,'body:lowerarm_r'),('body:lowerarm_l','body:hand_r'),('body:hand_l','body:lowerarm_r')]:
        if a in objects and b in objects:checks.append((a+' / '+b,objects[a],objects[b]))
       gauntlets={side:np.concatenate([v for k,v in objects.items() if k.startswith('glove_'+side+':')]) for side in ['l','r']}
       checks.append(('glove_l / glove_r',gauntlets['l'],gauntlets['r']))
       for side,other in [('l','r'),('r','l')]:
        for part in ['lowerarm','hand']:
         label='body:'+part+'_'+other
         checks.append(('glove_'+side+' / '+label,gauntlets[side],objects[label]))
       if row['kind'] in weapons and 'weapon_transform' in row:
        full=weapons[row['kind']];wt=np.array(row['weapon_transform']);weapon=transform(full,wt)
        # Only the intended hand-grip bands are exempted, by clipping triangles,
        # never by dropping a long shaft triangle that spans the grip and blade.
        trimmed=transform(weapon_trimmed[(row['kind'],row['two'])],wt)
        checks.append(('weapon / chest',weapon,chest))
        checks.append(('weapon / body:nonhand',weapon,np.concatenate(nonhand_mesh)))
        for label,triangles in objects.items():
         if label.startswith('body:') and not label.startswith('body:hand'):continue
         hand_contact=label.startswith('body:hand') or (label.startswith('glove_') and not ':lowerarm_' in label)
         checks.append(('weapon / '+label,trimmed if hand_contact else weapon,triangles))
      for pair_name,triangles,target in checks:
       count=crossings(triangles,target);tested+=1
       if count:
        bad=True;pair=group['pairs'].setdefault(pair_name,{'count':0,'first_p':row['p'],'last_p':row['p'],'max_triangle_crossings':0});pair['count']+=1;pair['last_p']=row['p'];pair['max_triangle_crossings']=max(pair['max_triangle_crossings'],count)
        detail={}
        if pair_name.endswith(' / chest'):
         detail={'rigid_torso_crossings':crossings(triangles,chest_rigid),'shoulder_strap_crossings':crossings(triangles,chest_straps),'flexible_side_band_crossings':crossings(triangles,chest_bands)}
        failures.append({'sample_index':ri,'sequence':row.get('sequence',0),'time_s':row.get('time_s',None),'clip':row['clip'],'kind':row['kind'],'two':row['two'],'phase':row['phase'],'p':row['p'],'pair':pair_name,'crossing_triangle_pairs':count,'actionable':actionable_contact(pair_name,detail),**detail})
      group['failing_samples']+=int(bad)
      if (ri+1)%41==0:print('ARM_CLEARANCE|'+key+'|'+json.dumps(group),flush=True)
    actionable=[f for f in failures if f['actionable']]
    actionable_samples=len({f['sample_index'] for f in actionable})
    result={'fixture_version':d.get('fixture_version',1),'controller_in_tree':d.get('controller_in_tree',False),'selection':{'sequences':args.sequences,'max_progress':args.max_progress,'stride':args.stride},'runtime_timing':d.get('runtime_timing',False),'actionable_failing_samples':actionable_samples,'actionable_pair_contacts':len(actionable),'documented_interface_pair_contacts':len(failures)-len(actionable),'modifier_sha256':d['modifier_sha256'],'arm_clearance_helper_sha256':d.get('arm_clearance_helper_sha256','not_recorded'),'extended_pair_checks':args.extended,'armor_visual_sha256':d.get('armor_visual_sha256','not_recorded'),'armor_upper_sha256':d.get('armor_upper_sha256','not_recorded'),'synthetic_crossing_control':'PASS','synthetic_separation_control':'PASS','method':__doc__,'samples':sum(g['samples'] for g in groups.values()),'failing_samples':sum(g['failing_samples'] for g in groups.values()),'tested_mesh_pairs':tested,'seconds':time.time()-start,'groups':groups,'failures':failures}
    result.update({k:v for k,v in d.items() if 'sha256' in k or k=='sources_unchanged_during_export'})
    result['hand_grip_exclusion']={kind:{'one_hand':grip_intervals(d,kind,False),'two_hand':grip_intervals(d,kind,True)} for kind in weapons if kind!='spear'}
    result['hand_grip_exclusion_source']='actual_exported_markers' if 'weapon_markers' in d else 'legacy_fixed_bands'
    result['forearm_weapon_tests']='full_weapon_without_grip_exclusion'
    json.dump(result,open(args.out,'w'),indent=2);print('RESULT|'+json.dumps({k:v for k,v in result.items() if k not in ['groups','failures','method']}))
    if (args.strict and failures) or (args.strict_rigid and actionable):raise SystemExit(1)
if __name__=='__main__':main()
