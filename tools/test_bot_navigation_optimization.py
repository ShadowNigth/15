#!/usr/bin/env python3
"""Compare optimized nearest-waypoint search with the previous algorithm.

Uses three shipped map graphs in a tiny isolated Godot project. Timings are
microbenchmarks, not gameplay FPS measurements.
"""
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='bot-nav-benchmark-') as tmp:
    project = Path(tmp)
    for src, dst in [('scripts/ai/BotNavigator.gd', 'BotNavigator.gd'),
                     ('tests/BotNavigationOptimizationTest.gd', 'test.gd')]:
        shutil.copyfile(ROOT / src, project / dst)
    for name in ('de_dust2', 'de_nuke', 'de_inferno'):
        shutil.copyfile(ROOT / f'data/maps/{name}.json', project / f'{name}.json')
    (project / 'project.godot').write_text('config_version=5\n[application]\nconfig/name="Nav benchmark"\n[autoload]\nRoundManager="*res://RoundManager.gd"\n')
    (project / 'RoundManager.gd').write_text('extends Node\nvar incendiary_areas: Array = []\nfunc get_incendiary_danger_at(_pos: Vector3) -> float: return 0.0\n')
    godot = str(ROOT / 'tools/godot/godot')
    subprocess.run([godot, '--headless', '--editor', '--path', str(project), '--import'], check=True, stdout=subprocess.DEVNULL)
    (project / 'test.tscn').write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://test.gd" id="1"]\n[node name="Test" type="Node"]\nscript = ExtResource("1")\n')
    subprocess.run([godot, '--headless', '--path', str(project), 'res://test.tscn'], check=True, timeout=120)
