#!/usr/bin/env python3
"""Run real PlayerController clean-view wiring in a reduced headless project.

Not a visual test. Requires unpacked packs and Godot 4.3; avoids importing all
maps and models together, which can exceed available memory.
"""
import argparse
import json
import os
import struct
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
    parser.add_argument('--render-dir', help='also capture real graphical frames to this directory (requires display)')
    parser.add_argument('--cuff-review', action='store_true', help='compare experimental cuff bindings')
    parser.add_argument('--agent-sleeve-review', action='store_true', help='compare source sleeve families against agent sleeves')
    parser.add_argument('--palm-reflection-review', action='store_true', help='capture diagnostic palm orientation comparison')
    parser.add_argument('--cuff-shrink-review', action='store_true', help='capture diagnostic cuff radial adjustment')
    parser.add_argument('--motion-baseline', action='store_true', help='compare offscreen action frames with the previous rig')
    parser.add_argument('--motion-review', action='store_true', help='capture representative action frames using installed cosmetics')
    parser.add_argument('--movement-audit', action='store_true', help='check GoldSrc movement and fixed menu setting')
    parser.add_argument('--animation-audit', action='store_true', help='audit animation poses with installed Archi skins on all weapons')
    parser.add_argument('--all-archi', action='store_true', help='capture every weapon and knife with Archi gloves')
    parser.add_argument('--alternate-arms', action='store_true', help='fetch pinned arm candidates and run alternative visual review')
    args = parser.parse_args()
    if (args.alternate_arms or args.all_archi or args.cuff_review or args.motion_review or args.motion_baseline or args.cuff_shrink_review or args.palm_reflection_review or args.agent_sleeve_review) and not args.render_dir: parser.error('--alternate-arms requires --render-dir')
    if args.motion_review or args.motion_baseline or args.cuff_shrink_review or args.palm_reflection_review or args.agent_sleeve_review: args.all_archi = True
    with tempfile.TemporaryDirectory(prefix='clean-real-player-') as temp:
        project = Path(temp)
        for name in ('scripts', 'data', 'scenes', 'assets/shaders', 'assets/models/clean_arms'):
            shutil.copytree(ROOT / name, project / name, ignore=shutil.ignore_patterns('*.import', '__pycache__'))
        for folder in ('assets/models/weapons', 'assets/models/native_view', 'assets/textures/clean_gloves', 'assets/polish', 'tests'):
            (project / folder).mkdir(parents=True, exist_ok=True)
        weapon_names = {'v_ak47', 'v_glock18', 'v_awp', 'v_knife'}
        if args.all_archi or args.animation_audit:
            weapon_names.update(v['v_model'] for v in json.loads((ROOT / 'data/weapons.json').read_text())['weapons'].values())
            weapon_names.update(v['v_model'] for v in json.loads((ROOT / 'data/knife_models.json').read_text())['options'])
        for name in sorted(weapon_names):
            shutil.copyfile(ROOT / f'assets/models/weapons/{name}.glb', project / f'assets/models/weapons/{name}.glb')
        shutil.copyfile(ROOT / 'assets/models/native_view/sas.glb', project / 'assets/models/native_view/sas.glb')
        if args.movement_audit:
            (project / 'assets/models/modern').mkdir(parents=True, exist_ok=True)
            for name in ('sas', 'phoenix'):
                shutil.copyfile(ROOT / f'assets/models/modern/{name}.glb', project / f'assets/models/modern/{name}.glb')
            (project / 'assets/maps').mkdir(parents=True, exist_ok=True)
            for name in ('de_dust2.glb', 'de_dust2_lm.png'):
                shutil.copyfile(ROOT / f'assets/maps/{name}', project / f'assets/maps/{name}')
            shutil.copytree(ROOT / 'assets/textures/sky', project / 'assets/textures/sky', ignore=shutil.ignore_patterns('*.import'))
        (project / 'assets/models/sport_gloves').mkdir(parents=True, exist_ok=True)
        glove_names = json.loads((ROOT / 'data/sport_gloves.json').read_text())['models'] if (args.all_archi or args.animation_audit) else ('v_ak47', 'v_knife')
        for name in (('v_ak47', 'v_knife', 'v_glock18', 'v_awp') if args.cuff_review else glove_names):
            shutil.copyfile(ROOT / f'assets/models/sport_gloves/{name}.glb', project / f'assets/models/sport_gloves/{name}.glb')
        (project / 'assets/models/archi_sleeves/glove_hand_all').mkdir(parents=True, exist_ok=True)
        for name in glove_names:
            if name != 'v_ak47':
                shutil.copyfile(ROOT / f'assets/models/archi_sleeves/glove_hand_all/{name}.glb', project / f'assets/models/archi_sleeves/glove_hand_all/{name}.glb')
        sleeve_names = sorted(weapon_names) if (args.all_archi or args.animation_audit) else (('v_ak47', 'v_knife', 'v_glock18', 'v_awp') if args.cuff_review else glove_names)
        ct_sleeves = project / 'assets/models/archi_sleeves'
        ct_sleeves.mkdir(parents=True, exist_ok=True)
        for name in sleeve_names:
            shutil.copyfile(ROOT / f'assets/models/archi_sleeves/{name}.glb', ct_sleeves / f'{name}.glb')
        shutil.copyfile(ROOT / 'assets/models/archi_sleeves/sleeve.png', ct_sleeves / 'sleeve.png')
        if args.cuff_shrink_review or args.motion_review:
            (project / 'assets/models/archi_sleeves/glove_hand').mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / 'assets/models/archi_sleeves/glove_hand/v_knife.glb', project / 'assets/models/archi_sleeves/glove_hand/v_knife.glb')
        sleeve_families = ('t_wrist', 't_armhand', 't_armjoint') if (args.cuff_shrink_review or args.motion_review) else ('t_wrist', 't_armhand')
        for family in sleeve_families:
            (project / f'assets/models/archi_sleeves/{family}').mkdir(parents=True, exist_ok=True)
            for name in sleeve_names:
                shutil.copyfile(ROOT / f'assets/models/archi_sleeves/{family}/{name}.glb', project / f'assets/models/archi_sleeves/{family}/{name}.glb')
            shutil.copyfile(ROOT / f'assets/models/archi_sleeves/{family}/bare_arm_133.png', project / f'assets/models/archi_sleeves/{family}/bare_arm_133.png')
        shutil.copytree(ROOT / 'assets/textures/sport_gloves/amphibious_ft', project / 'assets/textures/sport_gloves/amphibious_ft', ignore=shutil.ignore_patterns('*.import'))
        for name in ('amphibious_ft', '5033_10078'):
            shutil.copytree(ROOT / 'assets/textures/clean_gloves' / name, project / 'assets/textures/clean_gloves' / name, ignore=shutil.ignore_patterns('*.import'))
        for p in ('tests/ArchiAnimationAudit.gd', 'tests/ArchiAnimationAudit.tscn', 'tests/CleanPlayerIntegrationTest.gd', 'tests/CleanPlayerIntegrationTest.tscn', 'tests/CleanViewerIntegrationTest.gd', 'tests/CleanViewerIntegrationTest.tscn', 'tests/CleanRenderReview.gd', 'tests/CleanRenderReview.tscn', 'tests/CleanWeaponSurfaceAudit.gd', 'tests/CleanSurfaceGripProbe.gd', 'project.godot', 'icon.png'):
            shutil.copyfile(ROOT / p, project / p)
        for p in ('muzzle_fire.png',):
            file = ROOT / 'assets/polish' / p
            if file.exists(): shutil.copyfile(file, project / 'assets/polish' / p)
        if args.render_dir:
            # Old rig and maps are used only for side-by-side QA reference.
            for name in ('sport_native', 'moto_smoke_out'):
                shutil.copyfile(ROOT / f'assets/models/native_view/{name}.glb', project / f'assets/models/native_view/{name}.glb')
            for path in ('assets/textures/native_sport/amphibious_ft', 'assets/textures/moto_smoke_out'):
                shutil.copytree(ROOT / path, project / path, ignore=shutil.ignore_patterns('*.import'))
            # Copy the same HD maps used by the player for these four weapons.
            catalog = json.loads((ROOT / 'data/archi_materials.json').read_text())['materials']
            names = set()
            for name in sorted(weapon_names):
                with (ROOT / f'assets/models/weapons/{name}.glb').open('rb') as file:
                    file.read(12)
                    length, _ = struct.unpack('<II', file.read(8))
                    gltf = json.loads(file.read(length))
                names.update(m.get('name', '').lower() for m in gltf.get('materials', []))
            def copy_paths(item):
                if isinstance(item, dict):
                    for value in item.values(): copy_paths(value)
                elif isinstance(item, list):
                    for value in item: copy_paths(value)
                elif isinstance(item, str) and item.startswith('res://assets/'):
                    rel = Path(item.removeprefix('res://'))
                    if '..' in rel.parts: raise ValueError(f'Invalid texture path {rel}')
                    source = ROOT / rel
                    if source.is_file():
                        dest = project / rel
                        dest.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(source, dest)
            for name in names: copy_paths(catalog.get(name, {}))
            if args.all_archi:
                copy_paths(json.loads((ROOT / 'data/weapon_skins.json').read_text()))
        if args.palm_reflection_review:
            shutil.copytree(ROOT / 'assets/models/archi_sleeves/glove_reflection_test', project / 'assets/models/archi_sleeves/glove_reflection_test')
            shutil.copytree(ROOT / 'assets/models/archi_sleeves/glove_face_test', project / 'assets/models/archi_sleeves/glove_face_test')
        if args.agent_sleeve_review and os.environ.get('AGENT_SLEEVES_DIR'):
            shutil.copytree(os.environ['AGENT_SLEEVES_DIR'], project / 'assets/models/archi_family_test')
        if args.cuff_review and os.environ.get('CUFF_SLEEVES_DIR'):
            shutil.copytree(os.environ['CUFF_SLEEVES_DIR'], project / 'assets/models/archi_sleeve_test')
        if args.alternate_arms:
            import importlib.util
            spec = importlib.util.spec_from_file_location('alternative_arms', ROOT / 'tools/source/prepare_alternative_arms.py')
            helper = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(helper)
            helper.prepare(project / 'assets/models/alternative_arms')
        if args.movement_audit:
            for name in ('MovementProfileTest.gd', 'MovementProfileTest.tscn'):
                shutil.copyfile(ROOT / 'tests' / name, project / 'tests' / name)
        run([args.godot, '--headless', '--editor', '--path', str(project), '--import'], 600)
        output = run([args.godot, '--headless', '--path', str(project), 'res://tests/CleanPlayerIntegrationTest.tscn'], 600)
        marker = next((line for line in output.splitlines() if 'CLEAN PLAYER INTEGRATION:' in line), '')
        if not marker: raise RuntimeError('Missing integration result:\n' + output[-16000:])
        print(marker)
        for line in output.splitlines():
            if 'CLEAN RETARGET BENCHMARK:' in line or 'CLEAN EQUIP BENCHMARK:' in line: print(line)
            if 'SURFACE PROBE RESULT' in line or 'KNIFE LEFTWARD PROBE RESULT' in line or 'KNIFE CURL PROBE RESULT' in line or 'KNIFE FLEX PROBE RESULT' in line or 'KNIFE DEEP FLEX PROBE RESULT' in line or 'KNIFE TIP SURFACE PROBE RESULT' in line or 'KNIFE SPACING PROBE RESULT' in line: print(line)
        output = run([args.godot, '--headless', '--path', str(project), 'res://tests/CleanViewerIntegrationTest.tscn'], 600)
        marker = next((line for line in output.splitlines() if 'CLEAN VIEWER INTEGRATION:' in line), '')
        if not marker: raise RuntimeError('Missing viewer result:\n' + output[-16000:])
        print(marker)
        if args.movement_audit:
            output = run([args.godot, '--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/MovementProfileTest.tscn'], 600)
            marker = next((line for line in output.splitlines() if '[MOVEMENT] PASS:' in line), '')
            if not marker: raise RuntimeError('Missing movement result:\n' + output[-16000:])
            print(marker)
        if args.animation_audit:
            output = run([args.godot, '--headless', '--path', str(project), 'res://tests/ArchiAnimationAudit.tscn'], 1200)
            marker = next((line for line in output.splitlines() if 'ARCHI ANIMATION AUDIT:' in line), '')
            if not marker: raise RuntimeError('Missing animation audit result:\n' + output[-16000:])
            print(marker)
        if args.render_dir:
            destination = Path(args.render_dir).resolve()
            destination.mkdir(parents=True, exist_ok=True)
            env = dict(os.environ, CLEAN_CAPTURE_DIR=str(destination), CLEAN_PALM_REFLECTION_REVIEW='1' if args.palm_reflection_review else '0', CLEAN_ALTERNATE_ARMS='1' if args.alternate_arms else '0', CLEAN_ALL_ARCHI='1' if args.all_archi else '0', CLEAN_CUFF_REVIEW='1' if args.cuff_review else '0', CLEAN_MOTION_REVIEW='1' if args.motion_review else '0', CLEAN_MOTION_BASELINE='1' if args.motion_baseline else '0', CLEAN_CUFF_SHRINK_REVIEW='1' if args.cuff_shrink_review else '0', CLEAN_AGENT_SLEEVE_REVIEW='1' if args.agent_sleeve_review else '0')
            command = [args.godot, '--path', str(project), '--audio-driver', 'Dummy', '--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3', '--resolution', '960x540', 'res://tests/CleanRenderReview.tscn']
            result = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=1200, env=env)
            if result.returncode or any(x in result.stdout for x in ('SCRIPT ERROR:', 'Parse Error:', 'Compile Error:')):
                diagnostics = '\n'.join(line for line in result.stdout.splitlines() if 'ERROR:' in line or 'Error:' in line or 'failed' in line.lower())
                raise RuntimeError(f'Graphical capture failed ({result.returncode}):\n{diagnostics}\n{result.stdout[-16000:]}')
            marker = next((line for line in result.stdout.splitlines() if 'CLEAN RENDER CAPTURE:' in line), '')
            if not marker: raise RuntimeError('Missing capture marker:\n' + result.stdout[-16000:])
            print(marker)
            for line in result.stdout.splitlines():
                if 'MOTION CLIP UNAVAILABLE' in line or 'MOTION EMPTY FRAME' in line: print(line)
        print('PASS PlayerController and MainMenu wiring only; visual review and full gameplay still required.')


if __name__ == '__main__': main()
