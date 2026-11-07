#!/usr/bin/env python3
"""Two actual swords versus final LBS skin, rigid armor and each other.
All non-coplanar crossings are retained. An own-hand grip-surface crossing is
classified separately, not evidence of a natural grip. No marker-only all-clear.
"""
import argparse, collections, hashlib, inspect, json, pathlib, time
import numpy as np
from scipy.spatial import cKDTree
import arm_clearance_analyze as q

EMPTY=np.empty((0,3,3))
def cat(a):return np.concatenate(a) if len(a) else EMPTY

def witness(a,b):
    # Uses the IDENTICAL tested crossing predicate. Only the result is expanded.
    fn=inspect.getsource(q.crossings).replace('def crossings(a,b):','def crossed_triangles(a,b):').replace('return int(hit.sum())','return {"count":int(hit.sum()),"a":aa[hit][:12].tolist(),"b":bb[hit][:12].tolist()}')
    scope={'np':np,'cKDTree':cKDTree};exec(fn,scope)
    return scope['crossed_triangles'](a,b)

def blade_parts(data,side):
    return {p['mesh_name']+':'+str(p['part_child_index']):np.array(p['vertices']).reshape(-1,3,3) for p in data['weapons'][side]['parts']}

def hand_grip_parts(data,side):
    """Only the actual textured cylinder/wrap surfaces within 8 cm of own GripRight.
    Neither guard, blade, pommel, other hand nor any armor is exempted.
    """
    marker=np.array(data['weapons'][side]['markers'][data['weapons'][side]['own_hand_grip_marker']])
    assert np.max(abs(marker[[0,2]]))<1e-9
    lo,hi=marker[1]-.08,marker[1]+.08
    intended=[];other=[]
    for name,tris in blade_parts(data,side).items():
        if name.startswith(('TexturedGrip:','GripWrap')):
            intended.append(q.clip_y(q.clip_y(tris,lo,True),hi,False))
            other += [q.clip_y(tris,lo,False),q.clip_y(tris,hi,True)]
        else:other.append(tris)
    return cat(intended),cat(other)

class Fixture:
 def __init__(self,data):
    self.d=data;self.names=data['bones'];self.armor=[];self.skins=[]
    for m in data['armor']:
        label=m['label'];child=m['part_child_index']
        # Directly sourced from ArmorVisual._part spine_03 construction: ribbons
        # at children 3/10 are straps, 5/6/12/13 are side bands. No rigid exemption.
        flexible=label=='chest:spine_03' and child in [3,10,5,6,12,13]
        self.armor.append((label,child,m['bone'],np.array(m['vertices']).reshape(-1,3,3),flexible))
    for m in data['skin']:
        v=np.array(m['vertices']);b=np.array(m['bones'],int).reshape(len(v),-1);w=np.array(m['weights']).reshape(b.shape)
        ids=np.array([x['bone'] for x in m['bindings']],int);bp=np.array([x['pose'] for x in m['bindings']]);ind=np.array(m['indices'],int).reshape(-1,3)
        if not len(ind):ind=np.arange(len(v)).reshape(-1,3)
        sub={};union=np.zeros(len(ind),bool)
        for part in ['torso','head','upperarm_l','upperarm_r','lowerarm_l','lowerarm_r','hand_l','hand_r']:
            chosen=[i for i,n in enumerate(self.names) if (n in ['pelvis','spine_01','spine_02','spine_03','neck_01','clavicle_l','clavicle_r'] if part=='torso' else (n=='Head' if part=='head' else (n==part or (part.startswith('hand') and n.endswith(part[-2:]) and n.startswith(('thumb','index','middle','ring','pinky'))))))]
            mask=(w*np.isin(ids[b],chosen)).sum(1)[ind].mean(1)>.5;union|=mask
            if np.any(mask):sub['body:'+part]=ind[mask]
        sub['body:other']=ind[~union]
        local=np.array([np.einsum('ni,nij->nj',v,bp[b[:,j],:3])+bp[b[:,j],3] for j in range(b.shape[1])])
        self.skins.append((m['name'],local,b,w,ids,sub,ind))
    self.parts={s:blade_parts(data,s) for s in ['r','l']}
    self.full={s:cat(list(v.values())) for s,v in self.parts.items()}
    self.grips={s:hand_grip_parts(data,s) for s in ['r','l']}
 def objects(self,row):
    P=np.array(row['poses']);objects=collections.defaultdict(list);sources=collections.defaultdict(list)
    for label,child,bone,v,flexible in self.armor:
        key='chest:flexible' if flexible else ('chest:rigid' if label.startswith('chest:') else label)
        posed=q.transform(v,P[bone]);objects[key].append(posed);sources[key].append({'source':label+':child'+str(child),'vertices':posed})
    for mesh,local,b,w,ids,sub,indices in self.skins:
        vv=np.zeros((len(w),3))
        for j in range(b.shape[1]):
            t=P[ids[b[:,j]]];vv+=(np.einsum('ni,nij->nj',local[j],t[:,:3])+t[:,3])*w[:,j,None]
        for label,tri_ids in sub.items():
            objects[label].append(vv[tri_ids]);sources[label].append({'source':mesh,'vertices':vv[tri_ids],'vertex_indices':tri_ids,'binding_bones':ids[b],'weights':w})
    objects={k:cat(v) for k,v in objects.items()}
    for side in ['r','l']:
        W=np.array(row['weapons'][side]['transform']);key='weapon_'+side
        objects[key]=q.transform(self.full[side],W)
        for name,tris in self.parts[side].items():sources[key].append({'source':name,'vertices':q.transform(tris,W)})
        objects[key+':own_grip']=q.transform(self.grips[side][0],W);objects[key+':outside_grip']=q.transform(self.grips[side][1],W)
        marker=self.d['weapons'][side]['markers'][self.d['weapons'][side]['own_hand_grip_marker']][1]
        for name,tris in self.parts[side].items():
            if name.startswith(('TexturedGrip:','GripWrap')):
                outside=cat([q.clip_y(tris,marker-.08,False),q.clip_y(tris,marker+.08,True)])
            else:outside=tris
            sources[key+':outside_grip'].append({'source':name+' (outside own +/-8cm grip band)','vertices':q.transform(outside,W)})
    return objects,sources

def checks(objects,row):
    """Yield labels and explicit non-waiving classification. Full blade-bracer tests."""
    for side,other in [('r','l'),('l','r')]:
        weapon='weapon_'+side
        for label in objects:
            if label.startswith('weapon_'):continue
            if label=='body:hand_'+side and row.get('debug',{}).get('carry_mode')!='stowed':
                yield weapon+':own_grip',label,'intended_own_hand_grip'
                yield weapon+':outside_grip',label,'remote_or_rigid_crossing'
            else:yield weapon,label,'remote_or_rigid_crossing'
        # The source body upper arm shares shoulder skin influence with torso.
        # Keep these contacts under anatomical review, never silently pass them.
        for part in ['upperarm','lowerarm','hand']:
            arm='body:'+part+'_'+side
            for target in ['body:torso','body:head','chest:rigid','chest:flexible']:
                category='adjacent_shoulder_skin_review' if part=='upperarm' and target=='body:torso' else ('flexible_garment_interface' if part=='upperarm' and target=='chest:flexible' else 'remote_or_rigid_crossing')
                yield arm,target,category
            for remote in ['upperarm','lowerarm','hand']:
                if side=='r':yield arm,'body:'+remote+'_'+other,'remote_or_rigid_crossing'
        for label in objects:
            if label.startswith('shoulder_'+side+':'):
                yield label,'chest:rigid','remote_or_rigid_crossing';yield label,'chest:flexible','flexible_garment_interface'
            if label.startswith('glove_'+side+':'):
                for target in ['chest:rigid','chest:flexible','body:torso','body:head','body:upperarm_'+other,'body:lowerarm_'+other,'body:hand_'+other]:
                    yield label,target,'remote_or_rigid_crossing'
                if ':lowerarm_' in label:
                    yield label,'body:hand_'+side,'adjacent_wrist_armor_review'
    yield 'weapon_r','weapon_l','remote_or_rigid_crossing'
    for label in objects:
        if label.startswith('body:torso'):yield label,'chest:rigid','rigid_body_armor_crossing';yield label,'chest:flexible','flexible_garment_interface'

def describe_source(source,triangle,names):
    tris=source['vertices']
    if not len(tris):return None
    i=int(np.argmin(((tris-triangle)**2).sum((1,2))))
    if np.max(abs(tris[i]-triangle))>1e-6:return None
    out={'source':source['source'],'triangle_index':i}
    if 'vertex_indices' in source:
        verts=source['vertex_indices'][i];weights=collections.Counter()
        for vi in verts:
            for bone,w in zip(source['binding_bones'][vi],source['weights'][vi]):weights[names[bone]]+=float(w)/3
        out['source_vertex_ids']=verts.tolist();out['mean_skin_weights']={k:v for k,v in weights.items() if v>1e-5}
    return out

def geometry_controls():
    q.control()
    a=np.array([[[-1.,-1,0],[1,-1,0],[0,1,0]]]);b=np.array([[[0.,0,-1],[0,0,1],[.5,.5,1]]])
    assert witness(a,b)['count']==q.crossings(a,b)>0
    # A left-side mesh cannot vanish silently: even with separated right sword,
    # an injected off-hand crossing must still be counted by the bilateral loop.
    o={'weapon_r':b+[0,0,9],'weapon_l':b,'body:lowerarm_r':a}
    hits=[(x,y) for x,y,_ in checks(o,{}) if x in o and y in o and q.crossings(o[x],o[y])]
    assert ('weapon_l','body:lowerarm_r') in hits
    assert not any(x=='weapon_r' and y=='body:lowerarm_r' for x,y in hits)

def analyze(args):
    geometry_controls();d=json.load(open(args.input));assert d['sources_unchanged_during_export'];assert set(d['weapons'])=={'r','l'}
    assert d['weapons']['r']['instance_id']!=d['weapons']['l']['instance_id']
    fx=Fixture(d);failures=[];summaries=collections.Counter();sample_categories=collections.defaultdict(set);tested=0;start=time.time();grips=[];getter_errors=[]
    chosen=list(enumerate(d['rows']))
    if args.clips:chosen=[(i,r) for i,r in chosen if r['clip'] in args.clips.split(',')]
    for done,(ri,row) in enumerate(chosen):
        o,_=fx.objects(row)
        for a,b,category in checks(o,row):
            if a not in o or b not in o:continue
            n=q.crossings(o[a],o[b]);tested+=1
            if n:
                meta={k:row[k] for k in ['clip','phase','p','combo_index','attack_hand','stage','step','time_s']}
                failures.append({'sample_index':ri,**meta,'pair':a+' / '+b,'category':category,'crossing_triangle_pairs':n})
                summaries[category]+=1;sample_categories[category].add(ri)
        # Verify public per-hand attack getters correspond to that physical sword.
        for side in ['r','l']:
            wr=row['weapons'][side];G=np.array(row.get('skeleton_global_transform',d['skeleton_global_transform']))
            for marker,key in [('Base','getter_base_world'),('Tip','getter_tip_world')]:
                actual=q.transform(np.array(wr['markers_skeleton_space'][marker]),G)
                error=float(np.linalg.norm(actual-wr[key]))
                if error>1e-5:getter_errors.append({'sample_index':ri,'side':side,'marker':marker,'error_m':error})
            grips.append({'sample_index':ri,'side':side,'enabled':row['enabled'],'carry_mode':row.get('debug',{}).get('carry_mode'),'stage':row['stage'],'actual_own_grip_surface_crossings':q.crossings(o['weapon_'+side+':own_grip'],o['body:hand_'+side]),'outside_grip_surface_crossings':q.crossings(o['weapon_'+side+':outside_grip'],o['body:hand_'+side])})
        if (done+1)%30==0:print('DUAL_ANALYZE|'+str(done+1)+'/'+str(len(chosen))+'|seconds='+str(round(time.time()-start,1)),flush=True)
    strict=[f for f in failures if f['category'] in ['remote_or_rigid_crossing','rigid_body_armor_crossing','adjacent_wrist_armor_review']]
    # Exact representative witness per failing pair, with component provenance.
    representatives={}
    for f in failures:
        if f['category']=='intended_own_hand_grip':continue
        if f['pair'] not in representatives or representatives[f['pair']]['crossing_triangle_pairs']<f['crossing_triangle_pairs']:representatives[f['pair']]=f
    witnesses=[]
    for f in representatives.values():
        o,sources=fx.objects(d['rows'][f['sample_index']]);a,b=f['pair'].split(' / ');w=witness(o[a],o[b]);assert isinstance(w,dict) and w['count']==f['crossing_triangle_pairs']
        provenance=[]
        for aa,bb in zip(w['a'],w['b']):
            aa=np.array(aa);bb=np.array(bb)
            provenance.append({'a':[v for src in sources[a] if (v:=describe_source(src,aa,fx.names))],'b':[v for src in sources[b] if (v:=describe_source(src,bb,fx.names))]})
        witnesses.append({**f,'witness_triangles_a':w['a'],'witness_triangles_b':w['b'],'provenance':provenance})
    result={'method':__doc__,'samples':len(chosen),'tested_mesh_pairs':tested,'elapsed_s':time.time()-start,'synthetic_controls':'PASS including injected left-sword-only crossing','source_sha256_at_start':d['source_sha256_at_start'],'sources_unchanged_during_export':d['sources_unchanged_during_export'],'analyzer_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'geometry_predicate_sha256':hashlib.sha256(pathlib.Path(q.__file__).read_bytes()).hexdigest(),'category_pair_contacts':dict(summaries),'category_samples':{k:len(v) for k,v in sample_categories.items()},'strict_contact_frames':len({f['sample_index'] for f in strict}),'strict_contact_pairs':len(strict),'getter_mismatch_count':len(getter_errors),'getter_mismatches':getter_errors,'grip_surface_checks':grips,'failures':failures,'representative_witnesses':witnesses,'classification_sources':{'intended_own_hand_grip':'MeleeVisual._grip TexturedGrip/GripWrap only, actual exported own GripRight +/-0.08m. MeleeDualSwordPose owns each side independently. All raw contacts retained. No guard/blade/pommel/armor/opposite-hand exemption.','flexible_garment_interface':'ArmorVisual._part spine_03 child 3/10 shoulder ribbons and 5/6/12/13 side-band ribbons. Rigid chest always separate.','adjacent_shoulder_skin_review':'Body region mean influence >.5: upperarm and torso share an anatomical shoulder joint. Not passed or waived without exact source/visual review.','adjacent_wrist_armor_review':'ArmorUpperVisual._forearm lowerarm-bound cuff versus its same-side hand. Anatomical adjacency does not excuse penetration; strict flag retained.'},'limitations':['Surface crossing is not signed penetration depth.','Coplanarity, full containment, positive air gap and unsampled continuous-time collisions are not established.','Own grip contact count or perfect marker alignment does not establish natural grip.','Fixture uses six gait clips, actual sequential phases and normal 60-Hz modifiers, not input-driven gameplay.']}
    json.dump(result,open(args.out,'w'),indent=2)
    print('RESULT|'+json.dumps({k:result[k] for k in ['samples','tested_mesh_pairs','elapsed_s','category_pair_contacts','category_samples','strict_contact_frames','strict_contact_pairs','getter_mismatch_count']}))
    if args.strict and (strict or getter_errors):return 1
    return 0
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('input');p.add_argument('--out',required=True);p.add_argument('--clips',default='');p.add_argument('--strict',action='store_true');raise SystemExit(analyze(p.parse_args()))
