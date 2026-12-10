#!/usr/bin/env python3
"""Exercise the CS2-inspired HUD with a real PlayerController."""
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
with tempfile.TemporaryDirectory(prefix='hud-cs2-') as tmp:
    dest = Path(tmp)
    for folder in ('scripts', 'data', 'scenes', 'assets/shaders', 'assets/ui/vgui', 'assets/ui/native', 'assets/ui/teams', 'assets/ui/overviews', 'assets/ui/knives', 'assets/sprites', 'assets/polish', 'assets/textures/graffiti'):
        shutil.copytree(ROOT / folder, dest / folder, ignore=shutil.ignore_patterns('*.import'))
    files = ['project.godot', 'icon.png', 'tests/HudCS2Test.gd', 'tests/HudCS2Test.tscn',
             'assets/models/modern/sas.glb', 'assets/models/modern/fbi.glb', 'assets/models/modern/leet.glb', 'assets/models/modern/phoenix.glb',
             'assets/models/native_view/sas.glb', 'assets/models/native_view/fbi.glb', 'assets/models/native_view/sport_native.glb',
             'assets/models/weapons/v_ak47.glb', 'assets/models/weapons/v_m4a1.glb', 'assets/models/weapons/p_m4a1.glb',
             'assets/models/weapons/v_usp.glb', 'assets/models/weapons/v_glock18.glb',
             'assets/models/weapons/p_ak47.glb', 'assets/models/weapons/p_scout.glb', 'assets/models/weapons/p_usp.glb', 'assets/models/weapons/p_glock18.glb']
    for path in files:
        (dest / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest / path)
    if args.capture_dir:
        shutil.copytree(ROOT / 'assets/textures/archi', dest / 'assets/textures/archi', ignore=shutil.ignore_patterns('*.import'))
    godot = ROOT / 'tools/godot/godot'
    env = os.environ.copy()
    if args.capture_dir: env['HUD_CS2_CAPTURE_DIR'] = str(Path(args.capture_dir).resolve())
    cmds = [[str(godot), '--headless', '--path', str(dest), '--editor', '--import'],
            [str(godot), *([] if args.capture_dir else ['--headless']), '--path', str(dest), '--audio-driver', 'Dummy', '--fixed-fps', '60', 'res://tests/HudCS2Test.tscn']]
    for i, cmd in enumerate(cmds):
        proc = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600, env=env)
        if proc.returncode or any(token in proc.stdout for token in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:', '[HUD CS2] FAIL:')):
            raise SystemExit(proc.stdout[-30000:])
        if i:
            marker = next((line for line in proc.stdout.splitlines() if '[HUD CS2] PASS:' in line), '')
            if not marker: raise SystemExit('Missing test result:\n' + proc.stdout[-30000:])
            print(marker)
