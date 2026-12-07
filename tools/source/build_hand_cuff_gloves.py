#!/usr/bin/env python3
"""Generate the selected hand-aligned cuff for non-AK Sport weapon models.

Retains all finger bindings; AK uses the original cuff to preserve its turn.
"""
import argparse, copy, json
from pathlib import Path
from tools.source.build_sport_gloves import _source_rig, _build_model

ROOT = Path(__file__).resolve().parents[2]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    p.add_argument('--pilot-reflection', action='store_true')
    args = p.parse_args()
    refs, rig, inverse = _source_rig(args.source)
    names = {name.lower(): i for i, name in enumerate(rig.names)}
    for ref in refs:
        triangles = []
        for material, triangle in ref['triangles']:
            result = []
            for bone, pos, normal, uv, links in triangle:
                name = rig.names[bone].lower()
                if name.endswith('_foretwist'):
                    bone = names[name[:-10] + '_hand']
                result.append((bone, pos, normal, uv, [(bone, 1.0)]))
            triangles.append((material, result))
        ref['triangles'] = triangles
    names = sorted({v['v_model'] for v in json.loads((ROOT / 'data/weapons.json').read_text())['weapons'].values()} - {'v_ak47'})
    if args.pilot_reflection: names = ['v_awp', 'v_glock18', 'v_m4a1']
    args.output.mkdir(parents=True, exist_ok=True)
    for model in names:
        path = ROOT / 'assets/models/weapons' / (model + '.glb')
        try:
            data, report = _build_model(path, refs, rig, inverse, False, args.pilot_reflection)
        except AssertionError as error:
            if 'inward glove faces' not in str(error): raise
            flipped = copy.deepcopy(refs)
            for ref in flipped: ref['triangles'] = [(mat, [v[0], v[2], v[1]]) for mat, v in ref['triangles']]
            data, report = _build_model(path, flipped, rig, inverse, False, args.pilot_reflection)
        (args.output / (model + '.glb')).write_bytes(data)
        print(model, report)
    print('Generated', len(names), 'hand-aligned glove models')

if __name__ == '__main__': main()
