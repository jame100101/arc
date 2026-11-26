#!/usr/bin/env python3
"""Compare Movie Maker Master output with the retained rifle onset. Requires numpy and scipy."""
import argparse
from pathlib import Path
from scipy.io import wavfile
from scipy.signal import fftconvolve, find_peaks, resample_poly
import numpy as np, json
cli=argparse.ArgumentParser(description=__doc__)
cli.add_argument("trace",type=Path)
cli.add_argument("master",type=Path)
cli.add_argument("source",type=Path)
cli.add_argument("output",type=Path)
args=cli.parse_args()
d=json.loads(args.trace.read_text())
assert not d["failures"] and [r["ammo"] for r in d["trace"]]==[23,22,21,20] and [r["hits"] for r in d["trace"]]==[1,2,3,4]
fs, x=wavfile.read(args.master)
sr, source=wavfile.read(args.source)
assert fs==48000 and sr==44100 and x.shape[1]==source.shape[1]==2
peak=int(np.max(np.abs(x.astype("int32"))))
assert 0<peak<32767
a=x.astype(float).mean(axis=1)/32768
ref=resample_poly(source.astype(float),160,147,axis=0).mean(axis=1)[:int(.08*fs)]/32768
power=fftconvolve(a*a,np.ones(len(ref)),mode="valid")
corr=fftconvolve(a,ref[::-1],mode="valid")/(np.sqrt(np.maximum(power,1e-8))*np.linalg.norm(ref))
p,_=find_peaks(corr,height=.65,distance=int(.035*fs))
assert len(p)==4 and all(power[k]>1 for k in p)
rows=[]
for shot,k in zip(d["trace"],p):
 delay=k/fs-shot["frame"]/30
 assert abs(delay)<.034
 rows.append(dict(frame=shot["frame"],ammo=shot["ammo"],onset_seconds=float(k/fs),difference_ms=float(round(delay*1000,2)),normalized_match=float(corr[k])))
metric={"reference":"first 80 ms of retained LilMati sample, 44.1 to 48 kHz; mono comparison only", "sample_rate":fs,"channels":2,
 "peak_dbfs":float(20*np.log10(peak/32768)),"full_scale_samples":int(np.count_nonzero(np.abs(x.astype('int32'))>=32767)),"events":rows}
args.output.write_text(json.dumps(metric,indent=2));print(json.dumps(metric,indent=2))
