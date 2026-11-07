#!/usr/bin/env python3
import pathlib,sys,argparse,json,collections,hashlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import dual_sword_clearance_analyze as d

def category(f):
    a,b=f['pair'].split(' / ')
    if a.startswith('weapon') and b.startswith('weapon'):return 'sword_vs_sword'
    if a.startswith('weapon'):
        side=a[len('weapon_')]
        if b.startswith(('body:hand_','body:lowerarm_','body:upperarm_','glove_','shoulder_')):
            same=(b.endswith('_'+side) or b.startswith(('glove_'+side+':','shoulder_'+side+':')))
            return 'sword_vs_own_arm_hand_armor' if same else 'sword_vs_opposite_arm_hand_armor'
        return 'sword_vs_other_body_armor'
    if a.startswith('glove_') and ':lowerarm_' in a and b.startswith('body:lowerarm_'):return 'cuff_vs_own_forearm'
    if f['category']=='adjacent_wrist_armor_review':return 'cuff_vs_own_hand'
    if a=='body:torso' and b=='chest:rigid':return 'torso_vs_rigid_chest'
    if b=='chest:rigid':return 'arm_shoulder_vs_rigid_chest'
    return 'other_strict'
def main():
    ap=argparse.ArgumentParser();ap.add_argument('snapshots');ap.add_argument('report');ap.add_argument('--out',required=True);a=ap.parse_args();s=json.load(open(a.snapshots));r=json.load(open(a.report))
    strict=[f for f in r['failures'] if f['category'] in ['remote_or_rigid_crossing','rigid_body_armor_crossing','adjacent_wrist_armor_review']]
    contacts=collections.defaultdict(list)
    for f in strict:contacts[category(f)].append(f)
    grips=r['grip_surface_checks'];combat=[g for g in grips if g['carry_mode']=='combat']
    fx=d.Fixture(s);coverage=[]
    for mesh,local,b,w,ids,sub,ind in fx.skins:
        covered=set(map(tuple,__import__('numpy').concatenate(list(sub.values()))));source=set(map(tuple,ind));assert covered==source
        coverage.append({'mesh':mesh,'source_triangle_count':len(ind),'classified_triangle_count':sum(len(x) for x in sub.values()),'no_unclassified_holes':True})
    out={'snapshots':len(s['rows']),'skeleton_updates':s['snapshot_count'],'strict_pair_observations':len(strict),'strict_rows':len({f['sample_index'] for f in strict}),'groups':{k:{'observations':len(v),'rows':len({x['sample_index'] for x in v}),'contacts':v} for k,v in contacts.items()},'combat_hand_checks':len(combat),'combat_missing_actual_own_hilt_contact':sum(g['actual_own_grip_surface_crossings']==0 for g in combat),'combat_outside_hilt_crossings':sum(g['outside_grip_surface_crossings']>0 for g in combat),'draw_hand_contact_status':dict(collections.Counter('contact' if g['actual_own_grip_surface_crossings'] else 'no_contact' for g in grips if g['stage']=='draw')),'both_distinct_weapon_nodes':s['weapons']['r']['instance_id']!=s['weapons']['l']['instance_id'],'sword_mesh_part_counts':{k:len(v['parts']) for k,v in s['weapons'].items()},'sword_triangles':{k:sum(len(p['vertices'])//3 for p in v['parts']) for k,v in s['weapons'].items()},'body_coverage':coverage,'armor_part_count':len(s['armor']),'bones':len(s['bones']),'file_sha256':{p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest() for p in [a.snapshots,a.report]}}
    pathlib.Path(a.out).write_text(json.dumps(out,indent=2));print(json.dumps({k:v for k,v in out.items() if k not in ['groups','file_sha256']},indent=2));print('GROUPS',json.dumps({k:{'observations':len(v),'rows':len({x['sample_index'] for x in v})} for k,v in contacts.items()}))
if __name__=='__main__':main()
