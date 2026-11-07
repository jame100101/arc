import argparse,pathlib,json,sys,collections,numpy as np
ap=argparse.ArgumentParser();ap.add_argument('input');ap.add_argument('--reports',nargs='+',required=True);ap.add_argument('--project',required=True);ap.add_argument('--out',required=True);a=ap.parse_args();sys.path.insert(0,str(pathlib.Path(a.project)/'tools'));import dual_sword_clearance_analyze as q
D=json.load(open(a.input));fx=q.Fixture(D);rows=collections.defaultdict(list)
for f in a.reports:
 for x in json.load(open(f))['strict']:rows[x['row']].append(x)
out=[]
for i,cs in rows.items():
 r=D['rows'][i];o,_=fx.objects({**r,'poses':r['source_support_poses']})
 for c in cs:
  x,y=c['pair'].split(' / ');n=q.q.crossings(o[x],o[y]);out.append({**c,'clip':r['clip'],'stage':r['stage'],'source_crossing_triangle_pairs':n,'identical_involved_bones':None,'candidate_minus_source_count':c['crossing_triangle_pairs']-n})
pathlib.Path(a.out).write_text(json.dumps({'contacts':out,'non_sword_only':all('weapon_'not in x['pair'] for x in out),'candidate_only':[x for x in out if not x['source_crossing_triangle_pairs']],'changed':[x for x in out if x['candidate_minus_source_count']],'counts_by_clip':dict(collections.Counter(x['clip'] for x in out))},indent=2));print('candidate',len(out),'sourcezero',len([x for x in out if not x['source_crossing_triangle_pairs']]),'changed',len([x for x in out if x['candidate_minus_source_count']]))
