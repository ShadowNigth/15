#!/usr/bin/env python3
"""Exercise each knife finish, its menu option and the actual V/P/W models."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='knife-finishes-') as tmp:
    dest = Path(tmp)
    for folder in ('scripts', 'data', 'scenes', 'assets/shaders', 'assets/textures/cs2_catalog', 'assets/textures/cs2go_extra/knives'):
        shutil.copytree(ROOT / folder, dest / folder, ignore=shutil.ignore_patterns('*.import'))
    for path in ('project.godot', 'icon.png', 'tests/KnifeFinishTest.gd', 'tests/KnifeFinishTest.tscn'):
        (dest / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest / path)
    report = json.loads((ROOT / 'data/cs2go_knife_finishes.json').read_text())
    knives = json.loads((ROOT / 'data/knife_models.json').read_text())['options']
    ids = {r['knife'] for r in report['finishes']}
    for entry in knives:
        if entry['id'] not in ids: continue
        for kind in ('v_model','p_model','w_model'):
            path = 'assets/models/weapons/' + entry[kind] + '.glb'
            (dest / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / path, dest / path)
    godot = ROOT / 'tools/godot/godot'
    for args in (['--editor', '--import'], ['res://tests/KnifeFinishTest.tscn']):
        proc = subprocess.run([str(godot), '--headless', '--path', str(dest), *args], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
        if proc.returncode or any(s in proc.stdout for s in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:', '[KNIFE FINISHES] FAIL:')):
            raise SystemExit(proc.stdout[-30000:])
        if args[-1].endswith('KnifeFinishTest.tscn'):
            marker = next((line for line in proc.stdout.splitlines() if '[KNIFE FINISHES] PASS:' in line), '')
            if not marker: raise SystemExit('Missing result:\n' + proc.stdout[-20000:])
            print(marker)
