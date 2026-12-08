#!/usr/bin/env python3
"""Check main-menu routing and layout in a reduced Godot project."""
import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--capture-dir', help='save graphical screenshots (requires a display)')
args = parser.parse_args()
with tempfile.TemporaryDirectory(prefix='classic-menu-') as tmp:
    dest = Path(tmp)
    for folder in ('scripts', 'data', 'scenes', 'assets/shaders', 'assets/textures/sky', 'assets/textures/world', 'assets/ui/overviews'):
        shutil.copytree(ROOT / folder, dest / folder, ignore=shutil.ignore_patterns('*.import'))
    if args.capture_dir:
        shutil.copytree(ROOT / 'assets/textures/archi', dest / 'assets/textures/archi', ignore=shutil.ignore_patterns('*.import'))
    files = ['project.godot', 'icon.png', 'tests/ClassicMenuTest.gd', 'tests/ClassicMenuTest.tscn',
             'assets/maps/de_dust2.glb', 'assets/maps/de_dust2_lm.png',
             'assets/models/modern/sas.glb', 'assets/models/weapons/p_m4a1.glb',
             'assets/models/weapons/v_ak47.glb', 'assets/models/weapons/w_ak47.glb']
    for path in files:
        (dest / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest / path)
    godot = ROOT / 'tools/godot/godot'
    env = os.environ.copy()
    if args.capture_dir: env['CLASSIC_MENU_CAPTURE_DIR'] = str(Path(args.capture_dir).resolve())
    cmds = [[str(godot), '--headless', '--path', str(dest), '--editor', '--import'],
            [str(godot), *([] if args.capture_dir else ['--headless']), '--path', str(dest), '--audio-driver', 'Dummy', '--fixed-fps', '60', 'res://tests/ClassicMenuTest.tscn']]
    for i, cmd in enumerate(cmds):
        proc = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600, env=env)
        if proc.returncode or any(token in proc.stdout for token in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:', '[CLASSIC MENU] FAIL:')):
            raise SystemExit(proc.stdout[-25000:])
        if i:
            marker = next((line for line in proc.stdout.splitlines() if '[CLASSIC MENU] PASS:' in line), '')
            if not marker: raise SystemExit('Missing test result:\n' + proc.stdout[-25000:])
            print(marker)
