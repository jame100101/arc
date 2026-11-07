#!/usr/bin/env python3
import argparse,pathlib,hashlib,json
ap=argparse.ArgumentParser();ap.add_argument('snapshots');ap.add_argument('--project',required=True);ap.add_argument('--out',required=True);a=ap.parse_args();d=json.load(open(a.snapshots));root=pathlib.Path(a.project)
expected=d['source_sha256_at_start'];assert expected==d['source_sha256_at_end'];actual={};mismatch=[]
for name,hashval in expected.items():
 path=pathlib.Path(name) if name.startswith('/') else root/name
 actual[name]=hashlib.sha256(path.read_bytes()).hexdigest()
 if actual[name]!=hashval:mismatch.append(name)
r={'sources_match':not mismatch,'mismatched_paths':mismatch,'source_count':len(expected),'expected':expected,'actual':actual};pathlib.Path(a.out).write_text(json.dumps(r,indent=2));print('SOURCE_MATCH',r['sources_match'],'COUNT',r['source_count']);raise SystemExit(bool(mismatch))
