#!/usr/bin/env python3
"""Run real PlayerController clean-view wiring in a reduced headless project.

Not a visual test. Requires unpacked packs and Godot 4.3; avoids importing all
maps and models together, which can exceed available memory.
"""
import argparse
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run(command, timeout):
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=timeout)
    if result.returncode or any(token in result.stdout for token in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:')):
        raise RuntimeError(f'{command} failed ({result.returncode}):\n{result.stdout[-16000:]}')
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=str(ROOT / 'tools/godot/godot'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='clean-real-player-') as temp:
        project = Path(temp)
        for name in ('scripts', 'data', 'scenes', 'assets/shaders', 'assets/models/clean_arms'):
            shutil.copytree(ROOT / name, project / name, ignore=shutil.ignore_patterns('*.import', '__pycache__'))
        for folder in ('assets/models/weapons', 'assets/models/native_view', 'assets/textures/clean_gloves', 'assets/polish', 'tests'):
            (project / folder).mkdir(parents=True, exist_ok=True)
        for name in ('v_ak47', 'v_glock18', 'v_awp', 'v_knife'):
            shutil.copyfile(ROOT / f'assets/models/weapons/{name}.glb', project / f'assets/models/weapons/{name}.glb')
        shutil.copyfile(ROOT / 'assets/models/native_view/sas.glb', project / 'assets/models/native_view/sas.glb')
        for name in ('amphibious_ft', '5033_10078'):
            shutil.copytree(ROOT / 'assets/textures/clean_gloves' / name, project / 'assets/textures/clean_gloves' / name, ignore=shutil.ignore_patterns('*.import'))
        for p in ('tests/CleanPlayerIntegrationTest.gd', 'tests/CleanPlayerIntegrationTest.tscn', 'tests/CleanViewerIntegrationTest.gd', 'tests/CleanViewerIntegrationTest.tscn', 'project.godot', 'icon.png'):
            shutil.copyfile(ROOT / p, project / p)
        for p in ('muzzle_fire.png',):
            file = ROOT / 'assets/polish' / p
            if file.exists(): shutil.copyfile(file, project / 'assets/polish' / p)
        run([args.godot, '--headless', '--editor', '--path', str(project), '--import'], 600)
        output = run([args.godot, '--headless', '--path', str(project), 'res://tests/CleanPlayerIntegrationTest.tscn'], 600)
        marker = next((line for line in output.splitlines() if 'CLEAN PLAYER INTEGRATION:' in line), '')
        if not marker: raise RuntimeError('Missing integration result:\n' + output[-16000:])
        print(marker)
        output = run([args.godot, '--headless', '--path', str(project), 'res://tests/CleanViewerIntegrationTest.tscn'], 600)
        marker = next((line for line in output.splitlines() if 'CLEAN VIEWER INTEGRATION:' in line), '')
        if not marker: raise RuntimeError('Missing viewer result:\n' + output[-16000:])
        print(marker)
        print('PASS PlayerController and MainMenu wiring only; this does not validate visuals or complete gameplay.')


if __name__ == '__main__': main()
