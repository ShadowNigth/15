#!/usr/bin/env python3
"""Convert matching Rootns sleeve families to weapon rigs.

The exported parts use the same source/target foretwist mapping as Sport gloves.
--all generates assets for all models. The installed T look is shared across agents and
clipping and full animated compatibility still need review. Requires numpy/Pillow.
"""
import argparse
import copy
import json
from pathlib import Path
from PIL import Image
from tools.source.smd import parse_smd
from tools.source.build_sport_gloves import _source_rig, _build_model

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path, help='Sport_gloves directory')
    parser.add_argument('output', type=Path)
    parser.add_argument('--all', action='store_true', help='build every weapon viewmodel')
    parser.add_argument('--family', choices=('ct', 't', 'anarchist', 'balkan'), default='ct', help='source sleeve family')
    parser.add_argument('--wrist-rigid', action='store_true', help='experimental: keep T arm wrist vertices on foretwist')
    parser.add_argument('--hand-attachment', action='store_true', help='experimental T arm following hand for authored cuff alignment')
    args = parser.parse_args()
    refs, rig, inverse = _source_rig(args.source)
    names = {name.lower(): i for i, (name, _) in enumerate(refs[0]['nodes'])}
    families = {
        'ct': ('Ct Arms', ['ct_1.smd', 'ct_2.smd', 'ct_3.smd'], ['sleeve.bmp']),
        't': ('T Arms', ['t_arm.smd'], ['bare_arm_133.bmp']),
        'anarchist': ('Anarchist Arms', [f'anarchist_{i}.smd' for i in range(1, 5)] + ['t_arm.smd'], ['Sleeve.bmp', 'bare_arm_133.bmp']),
        'balkan': ('Balkan Arms', [f'balkan_{i}.smd' for i in range(1, 7)], ['sleeve_balkan.bmp']),
    }
    folder, filenames, textures = families[args.family]
    sleeves = []
    for filename in filenames:
        source = parse_smd(args.source / 'Rootns Rig' / folder / filename)
        remapped = copy.deepcopy(refs[0])
        remapped['triangles'] = []
        for material, triangle in source['triangles']:
            vertices = []
            for bone, pos, normal, uv, links in triangle:
                bone_name = source['nodes'][bone][0].lower()
                if args.wrist_rigid and args.family == 't' and bone_name.endswith('_hand'):
                    bone_name = bone_name[:-5] + '_foretwist'
                if args.hand_attachment and args.family == 't' and bone_name.endswith('_foretwist'):
                    bone_name = bone_name[:-10] + '_hand'
                target = names[bone_name]
                vertices.append((target, pos, normal, uv, [(target, 1.0)]))
            # Unlike the glove SMDs these sleeve faces have reversed winding.
            remapped['triangles'].append((material, [vertices[0], vertices[2], vertices[1]]))
        sleeves.append(remapped)
    args.output.mkdir(parents=True, exist_ok=True)
    models = sorted({v['v_model'] for v in json.loads((ROOT / 'data/weapons.json').read_text())['weapons'].values()} | {v['v_model'] for v in json.loads((ROOT / 'data/knife_models.json').read_text())['options']}) if args.all else ['v_ak47', 'v_awp', 'v_glock18', 'v_knife']
    for model in models:
        try:
            data, report = _build_model(ROOT / 'assets/models/weapons' / f'{model}.glb', sleeves, rig, inverse, False)
        except AssertionError as error:
            if 'inward glove faces' not in str(error): raise
            other = copy.deepcopy(sleeves)
            for item in other:
                item['triangles'] = [(mat, [tri[0], tri[2], tri[1]]) for mat, tri in item['triangles']]
            data, report = _build_model(ROOT / 'assets/models/weapons' / f'{model}.glb', other, rig, inverse, False)
        (args.output / f'{model}.glb').write_bytes(data)
        print(model, report)
    for name in textures:
        Image.open(args.source / 'Rootns Rig' / folder / name).convert('RGB').save(args.output / (Path(name).stem.lower() + '.png'))

if __name__ == '__main__': main()
