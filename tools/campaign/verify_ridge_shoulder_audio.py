#!/usr/bin/env python3
"""Validate aligned in-game shots and report each decoded stereo channel."""
import json, sys
from pathlib import Path
from scipy.io import wavfile
from scipy.signal import fftconvolve, find_peaks, resample_poly
import numpy as np

d = Path(sys.argv[1])
e = json.loads((d / "evidence.json").read_text())
assert not e["failures"] and [s["ammo"] for s in e["shots"]] == [23, 22]
fs, x = wavfile.read(d / "master.wav")
sr, src = wavfile.read(d / "../base/assets/audio/rifle-gun-shot-02.wav")
assert fs == 48000 and sr == 44100 and x.shape[1] == src.shape[1] == 2
assert np.max(np.abs(x.astype("int32"))) < 32767
def db(a): return round(float(20 * np.log10(max(1e-8,a))), 2)
s = x.astype(float) / 32768
a = s.mean(axis=1)
ref = resample_poly(src.astype(float), 160,147,axis=0).mean(axis=1)[:3840] / 32768
pwr = fftconvolve(a*a,np.ones(len(ref)),mode="valid")
corr = fftconvolve(a,ref[::-1],mode="valid")/(np.sqrt(np.maximum(pwr,1e-8))*np.linalg.norm(ref))
p, _ = find_peaks(np.where(pwr>0.45,corr,0),height=.61,distance=int(.035*fs))
assert len(p)==2, [(int(k),float(corr[k]),float(pwr[k])) for k in p]
rows=[]
for shot,k in zip(e["shots"],p):
    delay=k/fs-shot["frame"]/30
    assert abs(delay)<.05, delay
    window=s[k:k+3840]
    rms=np.sqrt(np.mean(window**2, axis=0))
    assert min(rms)>0.002
    rows.append(dict(frame=shot["frame"],ammo=shot["ammo"],sha_note="unchanged game Master",
        shoulder=shot["shoulder"],offset_m=shot["lateral"],
        onset_seconds=float(k/fs),difference_ms=round(delay*1000,2),normalized_match=round(float(corr[k]),4),
        L_peak_dbfs=db(max(abs(window[:,0]))),R_peak_dbfs=db(max(abs(window[:,1]))),
        L_rms_dbfs=db(rms[0]),R_rms_dbfs=db(rms[1])))
metric={"sample_rate":fs,"channels":2,"peak_dbfs":[db(v) for v in np.max(abs(s),axis=0)],"events":rows}
(d/"audio.json").write_text(json.dumps(metric,indent=2)+"\n")
print(json.dumps(metric,indent=2))
