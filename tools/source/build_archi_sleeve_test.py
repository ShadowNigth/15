#!/usr/bin/env python3
"""Diagnostic only: convert matching Rootns CT sleeves to selected weapon rigs.

The exported parts use the same source/target foretwist mapping as Sport gloves.
They are not shipped or applied in game; their compatibility with other agents,
weapons and poses needs validation. Requires numpy and Pillow.
"""
import argparse
import copy
from pathlib import Path
from PIL import Image
from tools.source.smd import parse_smd
from tools.source.build_sport_gloves import _source_rig, _build_model

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path, help='Sport_gloves directory')
    parser.add_argument('output', type=Path)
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
    for model in ['v_ak47', 'v_awp', 'v_glock18', 'v_knife']:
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
