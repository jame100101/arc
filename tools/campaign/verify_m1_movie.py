#!/usr/bin/env python3
"""Mechanical check only. Render/event semantics need independent image review."""
import argparse
import array
from fractions import Fraction
import json
import math
from pathlib import Path
import subprocess
import sys

W, H, FPS = 64, 36, 30


def cli():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("movie", type=Path)
    p.add_argument("marks", type=Path)
    p.add_argument("--need", action="append", default=[], help="Required marker ID; repeat in presentation order")
    p.add_argument("--min-duration", type=float, default=8)
    p.add_argument("--max-duration", type=float, default=180)
    p.add_argument("--max-mib", type=float, default=100)
    p.add_argument("--max-freeze", type=float, default=5)
    p.add_argument("--require-audio", action="store_true")
    p.add_argument("--json", type=Path, dest="out")
    return p.parse_args()


def capture(*args):
    x = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True, timeout=180)
    return x.stdout


def decode_rows(path, *, video):
    # Bound decoded bytes; output is intentionally tiny grayscale frames or mono PCM.
    if video:
        cmd = ["-map", "0:v:0", "-vf", f"scale={W}:{H}:flags=area,format=gray", "-an",
               "-fps_mode", "passthrough", "-threads", "1", "-f", "rawvideo", "-"]
    else:
        cmd = ["-map", "0:a:0", "-vn", "-ac", "1", "-ar", "8000", "-c:a", "pcm_s16le", "-f", "s16le", "-"]
    return capture("ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", "1", "-i", str(path), *cmd)


def analyze_audio(payload):
    wave = array.array("h")
    wave.frombytes(payload)
    if sys.byteorder != "little":
        wave.byteswap()
    peak = max(map(abs,wave), default=0)
    rms = math.sqrt(sum(v*v for v in wave) / max(1,len(wave)))
    active = sum(abs(v)>=16 for v in wave)
    return dict(seconds=len(wave)/8000,peak=peak,rms=round(rms,4),active_samples=active,
                state="signal_present" if peak>=32 and active>=32 else "silent_or_near_silent")


def marker_rows(doc):
    if isinstance(doc,list):
        return doc
    if isinstance(doc,dict):
        src=doc.get("events",doc.get("marks",doc.get("markers",doc)))
        if isinstance(src,dict):
            return [dict(v,id=k) if isinstance(v,dict) else dict(id=k,frame=v) for k,v in src.items()]
        return src
    raise ValueError("marker JSON must contain events, marks or markers")


def delta(a,b):
    return sum(abs(x-y) for x,y in zip(a,b))/len(a)


def verify(a):
    issues, report = [], {}
    def require(ok,desc):
        if not ok: issues.append(desc)

    size=a.movie.stat().st_size
    require(0<size<=a.max_mib*1024**2, "MP4 empty or exceeds size cap")
    if issues: return report,issues
    meta=json.loads(capture("ffprobe","-v","error","-count_frames","-show_streams","-show_format","-of","json",str(a.movie)))
    videos=[x for x in meta["streams"] if x["codec_type"]=="video"]
    audios=[x for x in meta["streams"] if x["codec_type"]=="audio"]
    require(len(videos)==1,"expected exactly one video stream")
    require(len(audios)<=1,"expected zero or one audio stream")
    require("mp4" in meta["format"].get("format_name","").split(","),"not an MP4-family container")
    if not videos: return report,issues
    stream=videos[0]
    duration=float(stream.get("duration",meta["format"]["duration"]))
    started=float(stream.get("start_time",0))
    require(a.min_duration<=duration<=a.max_duration, "video duration outside allowed range")
    require(abs(started)<=1/FPS, "video begins at unexpected nonzero timestamp")
    require((stream["width"],stream["height"])==(1280,720),"video is not 1280x720")
    require(Fraction(stream["avg_frame_rate"])==FPS and Fraction(stream["r_frame_rate"])==FPS,
            "video average or nominal FPS is not 30")
    require(stream["codec_name"]=="h264", "video is not H.264")
    if issues: return report,issues
    packet=decode_rows(a.movie,video=True)
    stride=W*H
    require(len(packet)%stride==0,"partial raw frame at decode end")
    frames=[packet[k:k+stride] for k in range(0,len(packet),stride)]
    n=len(frames)
    require(n==int(stream.get("nb_read_frames",-1)),"ffprobe and full decode frame counts disagree")
    require(abs(duration*FPS-n)<=1,"frame count and duration do not agree at 30 FPS")
    require(n>1,"first and last frames are not available")
    pts_meta=json.loads(capture("ffprobe","-v","error","-select_streams","v:0",
        "-show_entries","frame=best_effort_timestamp_time","-of","json",str(a.movie)))
    pts=[float(x["best_effort_timestamp_time"]) for x in pts_meta.get("frames",[]) if "best_effort_timestamp_time" in x]
    require(len(pts)==n and all(abs(timestamp-pts[0]-i/FPS)<0.002 for i,timestamp in enumerate(pts)),
        "presentation timestamps are missing or not uniformly aligned to 30 fps")
    if n<=1: return report,issues
    # Gray conversion normalizes H.264 limited-range black to zero.
    def stats(row):
        return [round(sum(row)/stride,3),max(row)-min(row)]
    def valid(row):
        mean,spread=stats(row)
        return mean>=5 and spread>=8
    def summary(row):
        return dict(mean=stats(row)[0],spread=stats(row)[1])
    require(valid(frames[0]) and valid(frames[-1]),"opening or final frame is black or visually flat")
    longest_black=longest_hold=cur_black=cur_hold=0
    last=frames[0]
    changes=[]
    for row in frames:
        cur_black=0 if valid(row) else cur_black+1
        longest_black=max(longest_black,cur_black)
        motion=delta(last,row)
        changes.append(motion)
        cur_hold=0 if motion>0.135 else cur_hold+1
        longest_hold=max(longest_hold,cur_hold)
        last=row
    require(longest_black<=FPS//2,"black/flat run exceeds 0.5 seconds")
    require(longest_hold/FPS<=a.max_freeze,"static/near-static run exceeds policy")
    require(sum(v>0.135 for v in changes)>=max(8,n//25),"too few visually changing frames")
    source=json.loads(a.marks.read_text())
    if isinstance(source,dict):
        if "rendered" in source: require(source["rendered"] is True,"route log is not a rendered run")
        if "failures" in source: require(source["failures"]==[],"route log contains failures")
        for key, expected in {"fps":FPS, "width":1280, "height":720}.items():
            if key in source: require(source[key]==expected,"route marker metadata disagrees: "+key)
    events=marker_rows(source)
    rows={}
    for event in events:
        mid=event.get("id",event.get("name",event.get("event",event.get("label"))))
        frame=event.get("frame",event.get("frame_index"))
        sec=event.get("seconds",event.get("time_s",event.get("timestamp")))
        if frame is None and sec is not None: frame=round(float(sec)*FPS)
        if not isinstance(mid,str) or not mid or not isinstance(frame,int) or isinstance(frame,bool):
            issues.append("malformed marker (expects id and zero-based frame or seconds)")
            continue
        if mid in rows:
            issues.append("duplicate marker ID: "+mid)
            continue
        if not 0<=frame<n:
            issues.append("marker outside decoded frame range: "+mid)
            continue
        if sec is not None:
            require(abs(float(sec)-frame/FPS)<=1/FPS,"marker seconds/frame disagreement: "+mid)
        window=frames[max(0,frame-5):min(n,frame+6)]
        require(valid(frames[frame]) and sum(map(valid,window))>=len(window)//2+1,"marker window flat/black: "+mid)
        rows[mid]=dict(frame=frame,seconds=round(frame/FPS,3),**summary(frames[frame]))
    require(len(rows)>=2,"too few valid event markers")
    required_frames=[]
    for mid in a.need:
        require(mid in rows,"missing named marker: "+mid)
        if mid in rows: required_frames.append(rows[mid]["frame"])
    require(all(x<y for x,y in zip(required_frames,required_frames[1:])), "named route markers out of order")
    sorted_frames=sorted({x["frame"] for x in rows.values()})
    require(len(sorted_frames)>=2 and sorted_frames[-1]-sorted_frames[0]>=FPS,"event markers must span at least one second")
    if len(sorted_frames)>=2:
        require(max(delta(frames[sorted_frames[0]],frames[j]) for j in sorted_frames[1:])>=0.75,
                "event frames do not show enough visual diversity")
    audio=analyze_audio(decode_rows(a.movie,video=False)) if audios else dict(state="absent")
    if a.require_audio: require(audio["state"]=="signal_present","non-silent actual source audio required")
    report.update(bytes=size,duration_seconds=duration,frames=n,fps=FPS,codec=stream["codec_name"],
                  first=summary(frames[0]),last=summary(frames[-1]),longest_black_frames=longest_black,
                  longest_near_static_frames=longest_hold,events=rows,audio=audio,
                  scope="Full video/audio stream decode plus mechanical event-frame checks; no semantic visual or audio claim.")
    return report,issues


def main():
    a=cli()
    try:
        report,issues=verify(a)
    except (subprocess.SubprocessError,OSError,ValueError,KeyError,TypeError,IndexError) as e:
        detail=e.stderr.decode("utf-8","replace") if isinstance(e,subprocess.CalledProcessError) and e.stderr else str(e)
        report,issues={},[detail.strip() or type(e).__name__]
    report["issues"]=issues
    report["passed"]=not issues
    data=json.dumps(report,indent=2,ensure_ascii=False)+"\n"
    print(data,end="")
    if a.out:
        a.out.write_text(data)
    return int(bool(issues))

if __name__=="__main__":
    sys.exit(main())
