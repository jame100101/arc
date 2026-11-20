"""Summarize actual recorded telemetry; no fabricated pass assertions."""
import json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
data=json.loads((root/'.audit/robot-systems/state.json').read_text())
rows=data['frames'];events=data['events'];chapters=[]
for row in rows:
 if not chapters or chapters[-1]['title']!=row['chapter']:
  chapters.append({'title':row['chapter'],'start_frame':row['frame'],'start_seconds':row['frame']/20,'end_frame':row['frame']})
 else:chapters[-1]['end_frame']=row['frame']
for c in chapters:c['duration_seconds']=(c['end_frame']-c['start_frame']+1)/20
checks={
 'slide_observed':any(x['state']==2 for x in rows),
 'air_observed':any(x['state']==1 for x in rows),
 'roll_observed':any(x['state']==3 for x in rows),
 'vault_observed':any(x['traverse']==1 for x in rows),
 'mantle_observed':any(x['traverse']==2 for x in rows),
 'rifle_equipped':any(e.get('rifle_equip_result') is True for e in events),
 'four_accepted_shots':sum(e.get('fire_result') is True for e in events)==4,
 'reload_accepted':any(e.get('reload_result') is True for e in events),
 'back_stow_completed':any(e.get('back_stowed') is True and e.get('equipped') is False for e in events),
 'sword_equipped':any(e.get('sword_equip_result') is True for e in events),
 'sword_hit_observed':max(r['hits'] for r in rows)>=1,
 'two_supply_cases':max(r['cargo'] for r in rows)==2,
 'battery_recovered':any(e.get('battery') is True for e in events),
 'gate_powered_open':any(e.get('powered') is True and e.get('gate_y',0)>=5.8 for e in events),
 'extraction_completed':any(e.get('mission_completed') is True for e in events),
}
for e in events:
 if 'armor_slot' in e:checks['armor_'+e['armor_slot']]=e['equipped']
 if 'equip' in e:checks['weapon_'+e['equip']]=e['result']
result={'frames':len(rows),'fps':20,'duration_seconds':len(rows)/20,'chapters':chapters,'checks':checks,'events':events,'limits':data['boundary'],'missing':data['missing']}
out=root/'docs/validation/robot-systems';out.mkdir(parents=True,exist_ok=True)
(out/'recorded-summary.json').write_text(json.dumps(result,ensure_ascii=False,indent=2))
print(json.dumps({'frames':result['frames'],'duration':result['duration_seconds'],'checks':checks},indent=2))
