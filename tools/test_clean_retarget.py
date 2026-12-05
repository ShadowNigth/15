#!/usr/bin/env python3
"""Isolated structural audit; not proof of rendering, contact or integration."""
import argparse
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]


def invoke(cmd, timeout, env=None):
    result = subprocess.run(cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout, env=env)
    if result.returncode or any(x in result.stdout for x in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:')):
        raise RuntimeError(f'Failed: {cmd}\n{result.stdout[-12000:]}')
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--all', action='store_true', help='test all viewmodels in small batches')
    parser.add_argument('--batch-size', type=int, default=6)
    parser.add_argument('--materials', action='store_true', help='also test fresh material and assembly samples')
    parser.add_argument('--all-finishes', action='store_true', help='test all fresh finishes; implies --materials')
    parser.add_argument('--godot', default=str(ROOT / 'tools/godot/godot'))
    args = parser.parse_args()
    if args.all_finishes: args.materials = True
    if args.batch_size < 1: parser.error('batch size must be positive')
    if args.all and args.materials: parser.error('--materials requires the default four viewmodels')
    if args.materials and args.batch_size < 4: parser.error('--materials requires batch size >= 4')
    models = sorted((ROOT / 'assets/models/weapons').glob('v_*.glb')) if args.all else [ROOT / f'assets/models/weapons/{x}.glb' for x in ('v_ak47','v_glock18','v_awp','v_knife')]
    if not models or any(not p.is_file() for p in models): raise FileNotFoundError('unpack assets first')
    for start in range(0, len(models), args.batch_size):
        batch = models[start:start+args.batch_size]
        with tempfile.TemporaryDirectory(prefix='clean-retarget-') as temp:
            project = Path(temp)
            for folder in ('scripts/rebuild','tests','assets/models/weapons','assets/models/clean_arms'):
                (project / folder).mkdir(parents=True, exist_ok=True)
            shutil.copytree(ROOT / 'assets/models/clean_arms', project / 'assets/models/clean_arms', dirs_exist_ok=True, ignore=shutil.ignore_patterns('*.import'))
            for p in batch: shutil.copyfile(p, project / 'assets/models/weapons' / p.name)
            for p in ('scripts/rebuild/CleanHandRetarget.gd','scripts/rebuild/CleanSurfaceSelection.gd','tests/CleanHandRetargetTest.gd','tests/CleanHandRetargetTest.tscn','tests/CleanSkinCoverageAudit.gd','tests/CleanSkinCoverageAudit.tscn','tests/CleanHandDeformationAudit.gd','tests/CleanHandDeformationAudit.tscn','tests/CleanAllClipsAudit.gd','tests/CleanAllClipsAudit.tscn','tests/CleanFingerTargetAudit.gd','tests/CleanFingerTargetAudit.tscn','tests/CleanAnimationPoseAudit.gd','tests/CleanAnimationPoseAudit.tscn','tests/CleanFingerDirectionAudit.gd','tests/CleanFingerDirectionAudit.tscn','tests/CleanWeaponSurfaceAudit.gd','tests/CleanWeaponSurfaceAudit.tscn'):
                shutil.copyfile(ROOT / p, project / p)
            if args.materials:
                (project / 'data').mkdir()
                (project / 'assets/textures/clean_gloves').mkdir(parents=True)
                for filename in ('clean_glove_materials.json', 'clean_glove_finishes.json', 'clean_view_agents.json', 'sport_gloves.json'):
                    shutil.copyfile(ROOT / 'data' / filename, project / 'data' / filename)
                finish_ids = [o['id'] for o in json.loads((ROOT / 'data/clean_glove_finishes.json').read_text())['finishes']] if args.all_finishes else ('amphibious_ft', 'superconductor_ft', 'vice_ft', '5033_10078')
                for finish in finish_ids:
                    shutil.copytree(ROOT / 'assets/textures/clean_gloves' / finish, project / 'assets/textures/clean_gloves' / finish, ignore=shutil.ignore_patterns('*.import'))
                for p in ('tests/CleanGameDataStub.gd', 'scripts/rebuild/CleanGloveMaterials.gd', 'scripts/rebuild/CleanViewAssembly.gd', 'scripts/rebuild/CleanViewSelection.gd', 'scripts/rebuild/CleanViewRuntime.gd', 'tests/CleanViewRuntimeTest.gd', 'tests/CleanViewRuntimeTest.tscn', 'tests/CleanViewSelectionTest.gd', 'tests/CleanViewSelectionTest.tscn', 'tests/CleanAllFinishesAssemblyTest.gd', 'tests/CleanAllFinishesAssemblyTest.tscn', 'tests/CleanGloveMaterialsTest.gd', 'tests/CleanGloveMaterialsTest.tscn', 'tests/CleanViewAssemblyTest.gd', 'tests/CleanViewAssemblyTest.tscn'):
                    shutil.copyfile(ROOT / p, project / p)
            (project / 'tests/weapons.json').write_text(json.dumps([p.stem for p in batch]))
            (project / 'project.godot').write_text('[application]\nconfig/name="Clean retarget audit"\n' + ('[autoload]\nGameData="*res://tests/CleanGameDataStub.gd"\n' if args.materials else '') + '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
            invoke([args.godot, '--headless', '--editor', '--path', str(project), '--import'], 600)
            result = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanHandRetargetTest.tscn'], 600)
            marker = next((line for line in result.splitlines() if 'CLEAN RETARGET TEST:' in line), '')
            if not marker: raise RuntimeError('Missing test marker')
            print([p.stem for p in batch], marker, flush=True)
            if not args.all:
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanAnimationPoseAudit.tscn'], 600)
                for line in output.splitlines():
                    if 'CLEAN ANIM ROTATIONS:' in line: print(line, flush=True)
                coverage = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanSkinCoverageAudit.tscn'], 600)
                marker = next((line for line in coverage.splitlines() if 'CLEAN SKIN COVERAGE:' in line), '')
                if not marker: raise RuntimeError('Missing coverage marker')
                print(marker, flush=True)
                env = dict(os.environ, CLEAN_DEFAULT_HANDS='1')
                default_coverage = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanSkinCoverageAudit.tscn'], 600, env)
                marker = next((line for line in default_coverage.splitlines() if 'CLEAN SKIN COVERAGE:' in line), '')
                if not marker: raise RuntimeError('Missing default-hands coverage marker')
                print(marker, flush=True)
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanHandDeformationAudit.tscn'], 600)
                edge = next((line for line in output.splitlines() if 'CLEAN WORST EDGE:' in line), '')
                if edge: print(edge, flush=True)
                marker = next((line for line in output.splitlines() if 'CLEAN DEFORMATION AUDIT:' in line), '')
                if not marker: raise RuntimeError('Missing deformation audit marker')
                print(marker, flush=True)
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanAllClipsAudit.tscn'], 600)
                marker = next((line for line in output.splitlines() if 'CLEAN ALL CLIPS AUDIT:' in line), '')
                if not marker: raise RuntimeError('Missing all-clips audit marker')
                print(marker, flush=True)
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanFingerDirectionAudit.tscn'], 600)
                marker = next((line for line in output.splitlines() if 'CLEAN DIRECTION AUDIT:' in line), '')
                if not marker: raise RuntimeError('Missing direction audit marker')
                print(marker, flush=True)
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanWeaponSurfaceAudit.tscn'], 600)
                for line in output.splitlines():
                    if 'SURFACE CASE:' in line or 'SURFACE SAMPLE:' in line or 'CLEAN WEAPON SURFACE AUDIT:' in line: print(line, flush=True)
                if 'CLEAN WEAPON SURFACE AUDIT:' not in output: raise RuntimeError('Missing surface audit marker')
                output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanFingerTargetAudit.tscn'], 600)
                marker = next((line for line in output.splitlines() if 'CLEAN FINGER TARGETS:' in line), '')
                if not marker: raise RuntimeError('Missing finger target audit marker')
                print(marker, flush=True)
            if args.materials:
                for test, label in [('CleanGloveMaterialsTest', 'CLEAN MATERIALS TEST:'), ('CleanViewAssemblyTest', 'CLEAN ASSEMBLY TEST:'), ('CleanViewSelectionTest', 'CLEAN SELECTION TEST:'), ('CleanViewRuntimeTest', 'CLEAN RUNTIME BRIDGE:')]:
                    output = invoke([args.godot, '--headless', '--path', str(project), f'res://tests/{test}.tscn'], 600)
                    marker = next((line for line in output.splitlines() if label in line), '')
                    if not marker: raise RuntimeError(f'Missing {label} marker')
                    print(marker, flush=True)
                if args.all_finishes:
                    output = invoke([args.godot, '--headless', '--path', str(project), 'res://tests/CleanAllFinishesAssemblyTest.tscn'], 600)
                    marker = next((line for line in output.splitlines() if 'CLEAN ALL FINISHES ASSEMBLY:' in line), '')
                    if not marker: raise RuntimeError('Missing all-finishes assembly marker')
                    print(marker, flush=True)
    print(f'PASS {len(models)} viewmodels; structural test only, visual validation still needed')


if __name__ == '__main__': main()
