#!/usr/bin/env python3
"""Encode native exact-pose PNGs with explicit one-second holds; never gameplay."""
from pathlib import Path
import json,subprocess,hashlib,sys
from PIL import Image,ImageDraw
p=Path(sys.argv[1]); manifest=json.loads((p/'manifest.json').read_text());frames=manifest['frames']
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
sequence=p/'native_held_frames';sequence.mkdir()
source_images=[]
for i,row in enumerate(frames):
 src=p/row['image']; assert Image.open(src).size==(2400,1500)
 source_images.append({'row':row['row'],'file':row['image'],'sha256':sha(src),'source_harness_frame':row['source_harness_frame'],'source_time_s':row['source_time_s'],'source_helper_sha256':row['source_helper_sha256']})
 for j in range(30):(sequence/f'{i*30+j:04d}.png').symlink_to(src.resolve())
video=p/'dual-sword-exact-grip-residual-review.mp4'
flt='scale=1728:1080:flags=lanczos,pad=1920:1080:96:0:color=black,setsar=1'
cmd=['ffmpeg','-nostdin','-framerate','30','-i',str(sequence/'%04d.png'),'-vf',flt,'-frames:v',str(len(frames)*30),'-c:v','libx264','-preset','fast','-crf','18','-pix_fmt','yuv420p','-an','-movflags','+faststart',str(video)]
(p/'encode-command.json').write_text(json.dumps(cmd,indent=2)+'\n');(p/'encoding-filter.txt').write_text(flt+'\n')
with open(p/'encode.log','w') as f:subprocess.run(cmd,stdout=f,stderr=subprocess.STDOUT,check=True)
with open(p/'full-decode.log','w') as f:subprocess.run(['ffmpeg','-nostdin','-v','error','-i',str(video),'-f','null','-'],stdout=f,stderr=subprocess.STDOUT,check=True)
assert (p/'full-decode.log').stat().st_size==0
probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames','-show_entries','format=duration,size','-of','json',str(video)]))
assert len(probe['streams'])==1 and probe['streams'][0]['codec_type']=='video'
assert int(probe['streams'][0]['nb_frames'])==len(frames)*30
assert float(probe['format']['duration'])==float(len(frames))
(p/'video-probe.json').write_text(json.dumps(probe,indent=2)+'\n')
dec=p/'decoded_review';dec.mkdir();checks=[]
for i,row in enumerate(frames):
 dest=dec/f'row_{row["row"]:04d}.png'
 subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-ss',str(i+.5),'-i',str(video),'-frames:v','1','-update','1',str(dest)],check=True)
 assert Image.open(dest).size==(1920,1080);checks.append({'row':row['row'],'decoded_file':str(dest),'seek_s':i+.5})
for page in range((len(checks)+3)//4):
 sheet=Image.new('RGB',(1200,720),'#10181f');draw=ImageDraw.Draw(sheet)
 for j,c in enumerate(checks[page*4:(page+1)*4]):
  im=Image.open(c['decoded_file']).convert('RGB');im.thumbnail((600,338));x=j%2*600;y=j//2*360;sheet.paste(im,(x,y));draw.text((x+10,y+340),f'Exact source row {c["row"]} | held replay, NOT gameplay',fill='white')
 sheet.save(dec/f'contact_{page+1}.jpg',quality=94)
provenance={'method':'Native Godot rendered full2400x1500 exact-source PNGs. Each frozen60Hz source pose held for exactly1second; no invented intermediate motion. Uniform0.72scale, original1.6aspect preserved inside1920x1080 with96pixel pillarboxes. No crop, no audio. Not gameplay.','source_manifest':str(p/'manifest.json'),'source_input':manifest['input'],'source_input_sha256':sha(Path(manifest['input'])),'source_images':source_images,'encoded_video':video.name,'sha256':sha(video),'frames':len(frames)*30,'duration_seconds':len(frames),'decoded_checkpoints':checks,'decode_complete':True,'visual_inspection_pending':True}
(p/'native-full-frame-provenance.json').write_text(json.dumps(provenance,indent=2)+'\n');print(json.dumps({'video':str(video),'sha256':sha(video),'duration':len(frames),'frames':len(frames)*30}))
