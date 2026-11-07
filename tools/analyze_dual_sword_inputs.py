#!/usr/bin/env python3
"""Summarize input evidence without treating grip markers as natural-motion proof."""
import json, sys
from pathlib import Path
p=Path(sys.argv[1]); data=json.loads((p/'input-frames.json').read_text())
rows=data['frames']; combats=[r for r in data['outcomes'] if 'trial' in r]; traversal=[r for r in data['outcomes'] if 'traversal' in r]
health=[r['actual_stats']['health'] for r in rows]; energy=[r['actual_stats']['energy'] for r in rows]
segments=list(dict.fromkeys(r['segment'] for r in rows))
timeline=[{'segment':segment,'start_seconds':next(r['seconds'] for r in rows if r['segment']==segment),'end_seconds':next(r['seconds'] for r in reversed(rows) if r['segment']==segment)} for segment in segments]
summary={
 'method':data['method'],'presentation_contract':data.get('presentation_contract','legacy capture'),'fixtures':data['fixtures'],'build':data['build'],'review_warning':data.get('review_warning',''),'simulation_fps':data['fps'],'delivery_fps':data['delivery_fps'],'compact_capture':data.get('compact_capture',False),
 'total_frames':data['total_frames'],'sampled_frames':len(rows),'duration_seconds':data['total_frames']/data['fps'],'input_events':len(data['input_events']),
 'failed_checks':data['failed_checks'],'checks':data['checks'],'new_audio_nodes':data['new_audio_nodes'],
 'timeline':timeline,'combat_cases':len(combats),'attacks_started':sum(r['attacks_started'] for r in combats),'accepted_unique_hits':sum(r['unique_hits'] for r in combats),
 'duplicate_hits':sum(r['duplicate_hits'] for r in combats),'whiff_hits':sum(r['hit_delta'] for r in combats if r['trial']=='whiff'),
 'whiff_max_hitstop':max((r['max_hitstop'] for r in combats if r['trial']=='whiff'),default=0),'hit_hands':[h for r in combats for h in r['hit_hands']],
 'nonfinite_samples':sum(not r['finite'] for r in rows),'two_handed_samples':sum(r['two_handed'] for r in rows),
 'max_right_grip_marker_error_m':max(r['grip_r'] for r in rows),'max_left_grip_marker_error_m':max((r['grip_l'] for r in rows if r['dual_wield']),default=0),
 'max_acquired_right_grip_marker_error_m':max((r['grip_r'] for r in rows if r.get('dual_combat_ready')),default=0),
 'max_acquired_left_grip_marker_error_m':max((r['grip_l'] for r in rows if r.get('dual_combat_ready')),default=0),
 'marker_limit':'Small marker errors only verify attachment consistency. They do not prove natural motion or absence of mesh clipping.',
 'acquisition_outcomes':[r for r in data['outcomes'] if r.get('acquisition')],
 'attacks_started_before_dual_ready':sum(r['event']=='attack_started' and r.get('dual_wield') and not r.get('dual_combat_ready',False) for r in data['events']),
 'readiness_limit':'Fixtures observe is_dual_combat_ready() for at most 240 real 60-Hz frames; waits are recorded and timeout is a failing assertion. Dedicated readiness tests separately cover early input edges.',
 'crouch_combat_outcomes':[r for r in combats if r.get('crouch_mode')],
 'crouch_source_label_contract':['Dual_Crouch_A_Right','Dual_Crouch_A_Left','Dual_Crouch_B_Right','Dual_Crouch_B_Left'],
 'standing_source_label_contract':['Dual_Lane_A_Right','Dual_Lane_A_Left','Dual_Lane_B_Right','Dual_Lane_B_Left'],
 'ctrl_input_events':[r for r in data['input_events'] if r.get('key')=='Ctrl'],
 'presentation_outcomes':[r for r in data['outcomes'] if 'presentation' in r],
 'pending_interruption_outcomes':[r for r in data['outcomes'] if r.get('pending_interruption')],
 'push_outcomes':[r for r in data['outcomes'] if r.get('push')],
 'wall_proximity_outcomes':[r for r in data['outcomes'] if r.get('wall_proximity')],
 'presentation_limit':'Positive actual material alpha is displayed geometry. Closed-hand equip and authorized temporary display retraction are inventory presentation, not physical back stow. Checks do not prove full mesh clearance or natural anatomy.',
 'guard_outcomes':[r for r in data['outcomes'] if r.get('guard')],'actual_health_range':[min(health),max(health)],'actual_energy_range':[min(energy),max(energy)],'traversal_cases':traversal,'combat_outcomes':combats,
 'runtime-source-sha256':'runtime-source-sha256.txt','capture-tool-sha256':'capture-tool-sha256.txt',
}
probe=p/'video-probe.json'
if probe.exists():
 summary['video']=json.loads(probe.read_text());summary['audio_streams']=sum(s.get('codec_type')=='audio' for s in summary['video']['streams'])
stability=p/'source-stability.diff'
if stability.exists():summary['source_changed_during_capture']=bool(stability.read_text().strip())
(p/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps({k:v for k,v in summary.items() if k not in ['checks','combat_outcomes','traversal_cases']},indent=2))

if data['failed_checks'] or summary.get('audio_streams',0) or summary.get('source_changed_during_capture',False):
 raise SystemExit(3)
