#!/usr/bin/env python3
"""Test real repo FieldVitals in an isolated Godot project with explicit doubles."""
import os, pathlib, shutil, subprocess, tempfile
here = pathlib.Path(__file__).resolve().parent
repo = here.parents[1]
with tempfile.TemporaryDirectory(prefix='arc-vitals-') as work:
    p = pathlib.Path(work)
    (p/'project.godot').write_text('config_version=5\n[application]\nconfig/name="ARC isolated vitals regression"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    shutil.copyfile(repo/'scripts/game/field_vitals.gd', p/'field_vitals.gd')
    for name in ('test.gd', 'player_stub.gd'):
        shutil.copyfile(here/(name+'.txt'), p/name)
    env = dict(os.environ)
    for key, leaf in [('XDG_CONFIG_HOME','config'),('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache')]:
        dest = p/leaf; dest.mkdir(); env[key] = str(dest)
    godot = os.environ.get('GODOT_BIN','godot')
    subprocess.run([godot,'--headless','--editor','--path',str(p),'--quit'],env=env,check=True,timeout=90)
    subprocess.run([godot,'--headless','--path',str(p),'--script','res://test.gd'],env=env,check=True,timeout=30)
