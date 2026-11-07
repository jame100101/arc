#!/usr/bin/env python3
"""Compare actual consecutive 60-Hz runtime updates; never compare across gaits.
Active sword speed is reported separately, never treated as passive-hand jitter.
"""
import argparse,json,pathlib,collections
import numpy as np

def position(row,part):
    return np.asarray(row[part][3] if part.endswith('weapon') else row[part],float)
def angle(a,b):
    a=np.asarray(a[:3]);b=np.asarray(b[:3]);return float(np.degrees(np.arccos(np.clip((np.trace(b@a.T)-1)/2,-1,1))))
def identity(r):return (r['clip'],r['clip_frame'],r['combo'],r['phase'],r['p'],r['enabled'],r['stage'])
def brief(row,prev):
    return {k:row[k] for k in ['clip','clip_frame','time','combo','phase','p','stage','carry_mode']}|{'previous_carry_mode':prev['carry_mode'],'previous_combo':prev['combo'],'previous_phase':prev['phase'],'previous_p':prev['p'],'previous_stage':prev['stage']}
def stats(rows):
    maxima={};handoffs=[];targeted={};large=[];allsteps=[]
    for prev,row in zip(rows,rows[1:]):
        if prev['clip']!=row['clip']:continue
        assert row['clip_frame']==prev['clip_frame']+1
        assert abs(row['time']-prev['time']-1/60)<1e-8
        metrics={part:float(np.linalg.norm(position(row,part)-position(prev,part))) for part in ['left_weapon','right_weapon','left_wrist','right_wrist','left_elbow','right_elbow']}
        metrics.update({side+'_weapon_deg':angle(prev[side+'_weapon'],row[side+'_weapon']) for side in ['left','right']})
        allsteps.append(brief(row,prev)|{'metrics':metrics})
        for part,step in metrics.items():
            key=row['clip']+'|'+row['stage']+'|'+part
            if step>maxima.get(key,{}).get('step',-1):maxima[key]=brief(row,prev)|{'step':step}
        if row['stage']=='chain':
            passive='left' if row['combo']%2==0 else 'right'
            for part in [passive+'_weapon',passive+'_wrist',passive+'_elbow',passive+'_weapon_deg']:
                key=row['clip']+'|combo'+str(row['combo'])+'|'+part
                step=metrics[part]
                if step>targeted.get(key,{}).get('step',-1):targeted[key]=brief(row,prev)|{'step':step}
            if metrics[passive+'_wrist']>.05:large.append(brief(row,prev)|{'passive_side':passive,'wrist_step_m':metrics[passive+'_wrist'],'elbow_step_m':metrics[passive+'_elbow'],'weapon_angle_deg':metrics[passive+'_weapon_deg']})
        if (row['combo'],row['phase'],row['stage'],row['carry_mode'])!=(prev['combo'],prev['phase'],prev['stage'],prev['carry_mode']):handoffs.append(brief(row,prev)|{'metrics':metrics})
    return {'maxima_by_gait_stage_part':maxima,'passive_chain_maxima':targeted,'phase_handoffs':handoffs,'passive_wrist_steps_over_5cm':large,'all_steps':allsteps}
def main():
    ap=argparse.ArgumentParser();ap.add_argument('baseline');ap.add_argument('final');ap.add_argument('--out',required=True);a=ap.parse_args()
    b=json.load(open(a.baseline));f=json.load(open(a.final));br=b['rows'];fr=f['rows']
    assert len(br)==len(fr)
    assert b['source_sha256_at_start']==b['source_sha256_at_end'];assert f['source_sha256_at_start']==f['source_sha256_at_end']
    bodymax=0.;active={'position_max_m':0.,'rotation_max_deg':0.};changed=[]
    for x,y in zip(br,fr):
        assert identity(x)==identity(y)
        for name in x['parts']:
            if name.startswith(('clavicle','upperarm','lowerarm','hand')):continue
            bodymax=max(bodymax,float(np.max(np.abs(np.asarray(x['parts'][name])-np.asarray(y['parts'][name])))))
        if y['stage']=='chain' and y['phase']=='attack':
            part='right_weapon' if y['combo']%2==0 else 'left_weapon'
            pm=float(np.linalg.norm(position(y,part)-position(x,part)));rd=angle(x[part],y[part])
            active['position_max_m']=max(active['position_max_m'],pm);active['rotation_max_deg']=max(active['rotation_max_deg'],rd)
    bs=stats(br);fs=stats(fr)
    for key,v in fs['passive_chain_maxima'].items():
        old=bs['passive_chain_maxima'][key]['step']
        changed.append({'key':key,'baseline_step':old,'final_step':v['step'],'delta':v['step']-old})
    out={'frames_each':len(fr),'fps':60,'consecutive_intervals_tested':len(fs['all_steps']),'cross_gait_resets_excluded':len({r['clip'] for r in fr})-1,'body_max_component_change':bodymax,'active_attack_path_change':active,'passive_maxima_comparison':changed,'baseline':bs,'final':fs,'limitations':['5 cm passive wrist step is an inspection trigger, not an anatomical or perceptual pass threshold.','Active-strike speed is not a continuity failure.','Only actual ordered fixture updates are compared; no across-gait or random phase jumps.']}
    pathlib.Path(a.out).write_text(json.dumps(out,indent=2))
    summary={k:out[k] for k in ['frames_each','fps','consecutive_intervals_tested','body_max_component_change','active_attack_path_change']}
    summary['baseline_passive_steps_over_5cm']=len(bs['passive_wrist_steps_over_5cm']);summary['final_passive_steps_over_5cm']=len(fs['passive_wrist_steps_over_5cm'])
    summary['crouch_right_B']=[v for v in changed if '|combo2|' in v['key'] and v['key'].startswith('crouch')]
    print(json.dumps(summary,indent=2))
if __name__=='__main__':main()
