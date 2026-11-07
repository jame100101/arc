#!/usr/bin/env python3
"""Unchanged exact bilateral checker plus unwaived cuff-vs-own-forearm pairs."""
import sys,pathlib,argparse,json,hashlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import dual_sword_clearance_analyze as d
original_checks=d.checks
def expanded_checks(objects,row):
    yield from original_checks(objects,row)
    for side in 'rl':
        yield 'glove_'+side+':lowerarm_'+side,'body:lowerarm_'+side,'rigid_body_armor_crossing'
d.checks=expanded_checks
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('input');ap.add_argument('--out',required=True);ap.add_argument('--clips',default='');ap.add_argument('--strict',action='store_true');args=ap.parse_args()
    code=d.analyze(args)
    r=json.load(open(args.out));r['additional_checks']={'wrapper_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'strict_unwaived_pairs':['glove_r:lowerarm_r / body:lowerarm_r','glove_l:lowerarm_l / body:lowerarm_l'],'purpose':'Check rigid cuff surfaces against their own forearm skin as well as the already-tested adjacent hand. No exemptions changed.'}
    pathlib.Path(args.out).write_text(json.dumps(r,indent=2));raise SystemExit(code)
