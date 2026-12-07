#!/usr/bin/env python3
"""Make a diagnostic AK GLB with only triangle index order reversed.

This is not a production correction. The original mesh and bones stay intact;
its wrist turn and arm overlap still need visual repair.
"""
import argparse
import numpy as np
from pathlib import Path
from tools.source.refine_weapon_animations import read_glb, write_glb

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    doc, data = read_glb(str(args.source))
    for mesh in doc['meshes']:
        for primitive in mesh['primitives']:
            accessor = doc['accessors'][primitive['indices']]
            view = doc['bufferViews'][accessor['bufferView']]
            dtype = {5125: '<u4', 5123: '<u2', 5121: 'u1'}[accessor['componentType']]
            if primitive.get('mode', 4) != 4 or accessor['count'] % 3 or view.get('byteStride'):
                raise ValueError('Expected tightly packed indexed triangles')
            offset = view.get('byteOffset', 0) + accessor.get('byteOffset', 0)
            indices = np.frombuffer(data, dtype=dtype, count=accessor['count'], offset=offset).reshape(-1, 3)
            indices[:, [1, 2]] = indices[:, [2, 1]]
    args.output.parent.mkdir(parents=True, exist_ok=True)
    write_glb(str(args.output), doc, data)

if __name__ == '__main__': main()
