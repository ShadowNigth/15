#!/usr/bin/env python3
"""Convert matching Rootns CT sleeves to weapon rigs.

The exported parts use the same source/target foretwist mapping as Sport gloves.
--all generates the installed assets. The CT look is shared across agents and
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
    args = parser.parse_args()
    refs, rig, inverse = _source_rig(args.source)
    names = {name.lower(): i for i, (name, _) in enumerate(refs[0]['nodes'])}
    sleeves = []
    for index in range(1, 4):
        source = parse_smd(args.source / 'Rootns Rig' / 'Ct Arms' / f'ct_{index}.smd')
        remapped = copy.deepcopy(refs[0])
        remapped['triangles'] = []
        for material, triangle in source['triangles']:
            vertices = []
            for bone, pos, normal, uv, links in triangle:
                target = names[source['nodes'][bone][0].lower()]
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
    Image.open(args.source / 'Rootns Rig' / 'Ct Arms' / 'sleeve.bmp').convert('RGB').save(args.output / 'sleeve.png')

if __name__ == '__main__': main()
