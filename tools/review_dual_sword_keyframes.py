#!/usr/bin/env python3
"""Decode delivered actual-input pixels. This never substitutes pose replay for gameplay."""
import json, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw
p=Path(sys.argv[1]);data=json.loads((p/'input-frames.json').read_text());rows=data['frames']
video=Path(sys.argv[2]) if len(sys.argv)>2 else p/'dual-sword-inputs-1080p30.mp4'
out=p/'decoded-keyframes';out.mkdir(exist_ok=True)
chosen={}
def add(row,reason):
 key=row['frame'];chosen.setdefault(key,{'row':row,'reasons':[]})['reasons'].append(reason)
for segment in dict.fromkeys(r['segment'] for r in rows):
 rs=[r for r in rows if r['segment']==segment]
 if not rs:continue
 for pos in [0,len(rs)//2,len(rs)-1]:add(rs[pos],'segment checkpoint')
 for attack_id in sorted({r['attack_id'] for r in rs if r['phase']=='attack'}):
  active=[r for r in rs if r['phase']=='attack' and r['attack_id']==attack_id]
  add(min(active,key=lambda r:abs(r['progress']-.38)),'active cut')
 if segment.startswith('traversal_'):
  active=[r for r in rs if r['controller_state']!='GROUND' or r['crouched']]
  for pos in [len(active)//4,len(active)//2,3*len(active)//4]:
   if active:add(active[min(pos,len(active)-1)],'original traversal checkpoint')
 for i in range(1,len(rs)):
  previous=rs[i-1].get('presentation',{}).get('hands',{})
  current=rs[i].get('presentation',{}).get('hands',{})
  for side in ['r','l']:
   if side not in previous or side not in current:continue
   old=previous[side];new=current[side]
   if old['displayed']!=new['displayed']:
    for j in [max(0,i-1),i,min(len(rs)-1,i+1)]:add(rs[j],f'{side} actual display edge')
   a=old['materials']['min_alpha'];b=new['materials']['min_alpha']
   if a>=.99999 and 0<b<.99999:add(rs[i],f'{side} actual material fade begins')
bookmarks=[]
for i,item in enumerate(sorted(chosen.values(),key=lambda v:v['row']['frame'])):
 r=item['row'];name=f"{i:03d}_{r['segment']}_frame_{r['frame']}.png"
 # Delivery is30fps: these checkpoints may round by one delivery frame. The separate
 # exact60Hz residual replay uses source pose IDs, not this seek operation.
 timestamp=max(0,r['seconds'])
 subprocess.run(['ffmpeg','-nostdin','-hide_banner','-loglevel','error','-ss',str(timestamp),'-i',str(video),'-frames:v','1','-update','1',str(out/name)],check=True)
 bookmarks.append({'file':name,'seek_seconds':timestamp,'source_harness_frame':r['frame'],'source_pose_process_frame':r.get('source_pose_process_frame'),'segment':r['segment'],'phase':r['phase'],'combo_index':r['combo_index'],'attack_hand':r['attack_hand'],'source_clip':r['source_clip'],'reasons':item['reasons']})
(out/'bookmarks.json').write_text(json.dumps(bookmarks,indent=2)+'\n')
for page in range((len(bookmarks)+11)//12):
 batch=bookmarks[page*12:(page+1)*12];sheet=Image.new('RGB',(1440,1200),(16,24,31));draw=ImageDraw.Draw(sheet)
 for j,r in enumerate(batch):
  im=Image.open(out/r['file']).convert('RGB');im.thumbnail((480,270));x=(j%3)*480;y=(j//3)*300;sheet.paste(im,(x,y));draw.text((x+7,y+272),f"{r['seek_seconds']:.2f}s {r['segment']}",fill='white')
 sheet.save(out/f'contact-sheet-{page+1}.jpg',quality=92)
print(json.dumps({'decoded':len(bookmarks),'directory':str(out),'video':str(video),'limit':'Selected30fps decoded checkpoints, not continuous mesh inspection. Use separate exact60Hz residual replay for single-frame contacts.'}))
