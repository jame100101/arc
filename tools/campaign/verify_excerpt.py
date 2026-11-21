#!/usr/bin/env python3
"""Compare one trace, raw sequence and full decoded video; does not claim manual review."""
import hashlib, json, pathlib, statistics, subprocess, sys

source, video, report = map(pathlib.Path, sys.argv[1:])
rows = [json.loads(line) for line in (source / "trace.jsonl").read_text().splitlines()]
frames = [r for r in rows if r["type"] == "frame"]
events = [r for r in rows if r["type"] == "event"]
ids = ["menu","start","ridge_ready","move_to_pickup","pickup_prompt","rifle_acquired","inventory","resumed","walk_after","end"]
assert [r["id"] for r in events] == ids
idx = {r["id"]:r["index"] for r in events}
assert [r["index"] for r in events] == sorted(set(idx.values()))
n = len(frames)
stride = 640*360*3
assert 140 <= n <= 200 and idx["menu"] == 0 and idx["end"] == n
assert (source / "frames.rgb").stat().st_size == n*stride
for i,r in enumerate(frames):
    assert r["index"] == i and r["bytes"] == (i+1)*stride and 0 <= r["wall_ms"] <= 105000
    if i:
        old = frames[i-1]
        assert r["process"] == old["process"]+1 and r["wall_ms"] >= old["wall_ms"]
        assert r["physics_delta"] == r["physics"]-old["physics"] >= 0
lo,hi = idx["ridge_ready"],idx["move_to_pickup"]
assert hi-lo >= 12 and frames[lo+11]["wall_ms"]-events[2]["wall_ms"] <= 12000
assert statistics.median(r["draw_gap_ms"] for r in frames[lo+2:lo+12]) <= 380
assert idx["rifle_acquired"]-idx["pickup_prompt"]>=12 and idx["resumed"]-idx["inventory"]>=12
assert frames[idx["inventory"]]["paused"] and not frames[idx["resumed"]]["paused"]
for begin,end in (("move_to_pickup","pickup_prompt"),("walk_after","end")):
    moving=frames[idx[begin]:idx[end]]
    assert len(moving)>=5 and statistics.median(r["physics_delta"] for r in moving)==3
assert not json.loads((source/"route.json").read_text())["failures"]

def run(*args):
    return subprocess.run(args, check=True, capture_output=True).stdout
probe=json.loads(run("ffprobe","-v","error","-show_streams","-show_frames","-of","json",str(video)))
stream,=probe["streams"]
assert stream["codec_name"]=="h264" and stream["pix_fmt"]=="yuv420p" and stream["width"]==640 and stream["height"]==360
assert stream["avg_frame_rate"]=="20/1" and len(probe["frames"])==n
for i,r in enumerate(probe["frames"]):
    assert abs(float(r["best_effort_timestamp_time"])-i/20)<0.00001
assert abs(float(stream["duration"])-n/20)<.001 and 0<video.stat().st_size<=12_000_000
decoded=run("ffmpeg","-v","error","-xerror","-i",str(video),"-f","rawvideo","-pix_fmt","rgb24","-")
assert len(decoded)==n*stride

def interior(index):
    view=memoryview(decoded)[index*stride:(index+1)*stride]
    return bytes(view[(y*640+x)*3+c] for y in range(50,305,10) for x in range(80,560,10) for c in range(3))
for index in (0,n-1,idx["ridge_ready"],idx["pickup_prompt"],idx["inventory"]):
    patch=interior(index)
    assert statistics.pstdev(patch)>8 and max(patch)-min(patch)>45
motion={}
for begin,end in (("move_to_pickup","pickup_prompt"),("walk_after","end")):
    samples=[interior(i) for i in range(idx[begin],min(idx[begin]+16,idx[end]))]
    deltas=[sum(abs(x-y) for x,y in zip(a,b))/len(a) for a,b in zip(samples,samples[1:])]
    motion[begin]=round(sum(d>=3.0 for d in deltas)/len(deltas),3)
    assert motion[begin]>=.25, (begin,motion[begin])
report.write_text(json.dumps(dict(frame_count=n,events=events,silent=True,wall_ms=frames[-1]["wall_ms"],
    video_sha256=hashlib.sha256(video.read_bytes()).hexdigest(),motion_fraction=motion,
    manual_decoded_legibility_review_required=True),indent=2)+"\n")
