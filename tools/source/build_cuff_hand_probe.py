#!/usr/bin/env python3
"""Build test-only knife glove with cuff vertices following the hand.

Does not change animation or finger vertices. For visual comparison only.
"""
import argparse
from pathlib import Path
from tools.source.build_sport_gloves import _source_rig, _build_model

ROOT = Path(__file__).resolve().parents[2]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    refs, rig, inverse = _source_rig(a.source)
    names = {name.lower(): i for i, name in enumerate(rig.names)}
    for ref in refs:
        tris = []
        for material, triangle in ref['triangles']:
            converted = []
            for bone, pos, normal, uv, links in triangle:
                name = rig.names[bone].lower()
                if name.endswith('_foretwist'):
                    bone = names[name[:-10] + '_hand']
                converted.append((bone, pos, normal, uv, [(bone, 1.0)]))
            tris.append((material, converted))
        ref['triangles'] = tris
    data, report = _build_model(ROOT / 'assets/models/weapons/v_knife.glb', refs, rig, inverse, False)
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_bytes(data)
    print('knife cuff-hand probe:', report)

if __name__ == '__main__': main()
