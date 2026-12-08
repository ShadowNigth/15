#!/usr/bin/env python3
"""Exercise the new skins through GameData and the actual firearm meshes."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='extra-skins-') as tmp:
    dest = Path(tmp)
    for folder in ('scripts', 'data', 'scenes', 'assets/shaders'):
        shutil.copytree(ROOT / folder, dest / folder, ignore=shutil.ignore_patterns('*.import'))
    for path in ('project.godot', 'icon.png', 'tests/ExtraWeaponSkinsTest.gd', 'tests/ExtraWeaponSkinsTest.tscn'):
        (dest / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest / path)
    specs = json.loads((ROOT / 'data/weapons.json').read_text())['weapons']
    report = json.loads((ROOT / 'data/cs2go_cosmetics.json').read_text())
    for row in report['weapons']:
        if '/cs2go_extra/' not in row['texture']: continue
        for path in (row['texture'].removeprefix('res://'), 'assets/models/weapons/' + specs[row['weapon']]['v_model'] + '.glb'):
            (dest / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / path, dest / path)
    godot = ROOT / 'tools/godot/godot'
    for args in (['--editor', '--import'], ['res://tests/ExtraWeaponSkinsTest.tscn']):
        proc = subprocess.run([str(godot), '--headless', '--path', str(dest), *args], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
        if proc.returncode or any(s in proc.stdout for s in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:', '[EXTRA SKINS] FAIL:')):
            raise SystemExit(proc.stdout[-20000:])
        if args[-1].endswith('ExtraWeaponSkinsTest.tscn'):
            marker = next((line for line in proc.stdout.splitlines() if '[EXTRA SKINS] PASS:' in line), '')
            if not marker: raise SystemExit('Missing test result:\n' + proc.stdout[-20000:])
            print(marker)
