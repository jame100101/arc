#!/usr/bin/env python3
"""Preliminary gate: real consecutive transforms, then actual hilt/arm surfaces.
The configurable continuity budgets are inspection limits, not anatomy claims.
This focused gate does not replace the complete bilateral mesh analysis.
"""
import argparse,collections,hashlib,json,pathlib,sys,time
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import dual_sword_clearance_analyze as d

def angle(a,b):
    a=np.asarray(a)[:3];b=np.asarray(b)[:3]
    ua,_,va=np.linalg.svd(a);ub,_,vb=np.linalg.svd(b);a=ua@va;b=ub@vb
    return float(np.degrees(np.arccos(np.clip((np.trace(b@a.T)-1)/2,-1,1))))
def position(row,part):
    if part.endswith('_weapon'):return np.asarray(row[part][3])
    return np.asarray(row['parts'][part][3])
def frame(row):return {k:row[k] for k in ['clip','clip_frame','stage','combo','phase','p','carry_mode','acquired']}
def returning(row):return row['stage']=='chain' and row['combo']>0 and (row['phase']=='windup' or (row['phase']=='attack' and row['p']<=.8))
def main():
    ap=argparse.ArgumentParser();ap.add_argument('snapshots');ap.add_argument('temporal');ap.add_argument('--out',required=True)
    ap.add_argument('--max-hand-step',type=float,default=.075);ap.add_argument('--max-passive-step',type=float,default=.075);ap.add_argument('--max-orientation-deg',type=float,default=25.)
    ap.add_argument('--check-mesh-even-if-temporal-fails',action='store_true');a=ap.parse_args();s=json.load(open(a.snapshots));t=json.load(open(a.temporal));rows=t['rows'];assert t['source_sha256_at_start']==t['source_sha256_at_end'];assert s['source_sha256_at_start']==t['source_sha256_at_start']
    lookup={(r['clip'],r['clip_frame']):r for r in rows};failures=[];peaks={};intervals=0;ready_errors=[];ready_handoffs=[];basis_errors=[];joint_rotation_peaks={}
    def record(key,value,row,prev,limit):
        event={'value':value,'limit':limit,**frame(row),'previous_phase':prev['phase'],'previous_combo':prev['combo'],'previous_clip_frame':prev['clip_frame']}
        if value>peaks.get(key,{}).get('value',-1):peaks[key]=event
        if value>limit:failures.append({'kind':key,**event})
    for clip in sorted({r['clip'] for r in rows}):
        clip_rows=[r for r in rows if r['clip']==clip]
        first_chain=next(r for r in clip_rows if r['stage']=='chain')
        if not first_chain['acquired']:ready_errors.append({'error':'Not acquired before first chain',**frame(first_chain)})
        if not any(r['acquired'] for r in clip_rows):ready_errors.append({'error':'Never acquired in this gait','clip':clip})
    for row in rows:
        if row['carry_mode']=='combat' and not row['acquired']:ready_errors.append({'error':'Combat carry declared before actual acquisition',**frame(row)})
        if row['acquired'] and not row['enabled']:ready_errors.append({'error':'Acquired while combat disabled',**frame(row)})
        for key,transform in [('right_weapon',row['right_weapon']),('left_weapon',row['left_weapon']),('hand_r',row['parts']['hand_r']),('hand_l',row['parts']['hand_l'])]:
            matrix=np.asarray(transform,dtype=float);basis=matrix[:3]
            if not np.isfinite(matrix).all() or abs(np.linalg.det(basis)-1)>1e-4 or np.max(np.abs(basis@basis.T-np.eye(3)))>1e-4:
                basis_errors.append({'part':key,'error':'Nonfinite, reflected, scaled or nonorthonormal final frame',**frame(row)})
    for prev,row in zip(rows,rows[1:]):
        if row['clip']!=prev['clip']:continue
        assert row['clip_frame']==prev['clip_frame']+1 and abs(row['time']-prev['time']-1/60)<1e-8;intervals+=1
        acquisition=row['stage'] in ['draw','ready'] or row.get('acquisition_state',{}).get('mode')=='draw';ret=returning(row)
        if not acquisition and not ret:continue
        for side,word in [('r','right'),('l','left')]:
            passive=side==('l' if row['combo']%2==0 else 'r')
            if not acquisition and not passive:continue
            group='acquisition' if acquisition else 'passive_return'
            for joint in ['clavicle','upperarm','lowerarm']:
                name=joint+'_'+side
                if name in row['parts'] and name in prev['parts']:
                    value=angle(prev['parts'][name],row['parts'][name]);key=group+'|'+name
                    if value>joint_rotation_peaks.get(key,{}).get('value',-1):joint_rotation_peaks[key]={'value':value,**frame(row),'previous_clip_frame':prev['clip_frame']}
            for part in ['hand_'+side,'lowerarm_'+side]:
                record(group+'|'+part+'_step_m',float(np.linalg.norm(position(row,part)-position(prev,part))),row,prev,a.max_hand_step if acquisition else a.max_passive_step)
            record(group+'|hand_'+side+'_rotation_deg',angle(prev['parts']['hand_'+side],row['parts']['hand_'+side]),row,prev,a.max_orientation_deg)
            if ret and passive:
                part=word+'_weapon';record(group+'|'+part+'_step_m',float(np.linalg.norm(position(row,part)-position(prev,part))),row,prev,a.max_passive_step)
                record(group+'|'+part+'_rotation_deg',angle(prev[part],row[part]),row,prev,a.max_orientation_deg)
        if row['acquired'] and not prev['acquired']:ready_handoffs.append({'current':frame(row),'previous':frame(prev)})
        if row['acquired']:
            for side,word in [('r','right'),('l','left')]:
                error=float(np.linalg.norm(np.asarray(row['palms'][side])-np.asarray(row[word+'_weapon'][3])))
                if error>.003:ready_errors.append({'side':side,'error_m':error,**frame(row)})
            if row['carry_mode']!='combat':ready_errors.append({'error':'Acquired flag without combat carry',**frame(row)})
    result={'gate':'PRELIMINARY; full bilateral geometry still required','source_sha256':t['source_sha256_at_start'],'script_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'frames':len(rows),'consecutive_intervals':intervals,'budgets':{'hand_step_m':a.max_hand_step,'passive_step_m':a.max_passive_step,'orientation_deg':a.max_orientation_deg,'ready_palm_error_m':.003},'peaks':peaks,'additional_joint_rotation_peaks_for_review':joint_rotation_peaks,'temporal_failures':failures,'readiness_marker_failures':ready_errors,'basis_errors':basis_errors,'ready_handoffs':ready_handoffs,'mesh_status':'NOT RUN','mesh_failures':[],'own_hilt_checks':[]}
    print('TEMPORAL_GATE|'+json.dumps({'failures':len(failures),'readiness_errors':len(ready_errors),'basis_errors':len(basis_errors),'peaks':{k:v['value'] for k,v in peaks.items()}}),flush=True)
    if (not failures and not ready_errors and not basis_errors) or a.check_mesh_even_if_temporal_fails:
        fx=d.Fixture(s);selected=[(i,r) for i,r in enumerate(s['rows']) if r['stage'] in ['draw','ready'] or returning(lookup[(r['clip'],r['step'])])];tested=0;start=time.time()
        for count,(i,row) in enumerate(selected):
            trace=lookup[(row['clip'],row['step'])];o,src=fx.objects(row)
            for side in 'rl':
                own='weapon_'+side;hand='body:hand_'+side
                contact=d.q.crossings(o[own+':own_grip'],o[hand]);result['own_hilt_checks'].append({'sample_index':i,'side':side,'acquired':trace['acquired'],'contact_triangle_pairs':contact})
                if trace['acquired'] and not contact:result['mesh_failures'].append({'sample_index':i,'side':side,'error':'Acquired without actual own-hilt skin surface contact'})
                pairs=[(own+':outside_grip',hand),(own,'body:lowerarm_'+side),(own,'body:upperarm_'+side)]
                pairs.extend((own,k) for k in o if k.startswith('glove_'+side+':'))
                for x,y in pairs:
                    n=d.q.crossings(o[x],o[y]);tested+=1
                    if n:
                        parts=[{'part':p['source'],'triangle_pairs':c} for p in src[x] if (c:=d.q.crossings(p['vertices'],o[y]))]
                        result['mesh_failures'].append({'sample_index':i,**frame(trace),'pair':x+' / '+y,'triangle_pairs':n,'components':parts})
            if (count+1)%100==0:print('ACQUISITION_MESH|'+str(count+1)+'/'+str(len(selected))+'|seconds='+str(round(time.time()-start,1)),flush=True)
        result.update(mesh_status='PASS' if not result['mesh_failures'] else 'FAIL',mesh_rows=len(selected),mesh_pairs=tested,mesh_seconds=time.time()-start)
    result['pass']=not failures and not ready_errors and not basis_errors and result['mesh_status']=='PASS'
    pathlib.Path(a.out).write_text(json.dumps(result,indent=2));print('ACQUISITION_GATE|'+json.dumps({k:result[k] for k in ['pass','mesh_status']}));return 0 if result['pass'] else 1
if __name__=='__main__':raise SystemExit(main())
