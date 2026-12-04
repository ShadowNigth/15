#!/usr/bin/env python3
"""Convert a static Source reference SMD into a diagnostic skinned GLB.

Supports node hierarchy, one reference skeleton and up to four weights per
vertex. It is deliberately not a general SMD importer (no animations). Source
units and Euler rotations are retained. No external texture is redistributed.
"""
import json
import math
import re
import shlex
import struct
from pathlib import Path


def identity():
    return [[float(i == j) for j in range(4)] for i in range(4)]


def multiply(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def bone_transform(position, angles):
    # Source SMD rotations are radians and use Rz * Ry * Rx.
    x, y, z = (a / 2 for a in angles)
    sx, sy, sz = math.sin(x), math.sin(y), math.sin(z)
    cx, cy, cz = math.cos(x), math.cos(y), math.cos(z)
    qx, qy, qz, qw = sx*cy*cz - cx*sy*sz, cx*sy*cz + sx*cy*sz, cx*cy*sz - sx*sy*cz, cx*cy*cz + sx*sy*sz
    m = identity()
    m[0][:3] = [1-2*(qy*qy+qz*qz), 2*(qx*qy-qz*qw), 2*(qx*qz+qy*qw)]
    m[1][:3] = [2*(qx*qy+qz*qw), 1-2*(qx*qx+qz*qz), 2*(qy*qz-qx*qw)]
    m[2][:3] = [2*(qx*qz-qy*qw), 2*(qy*qz+qx*qw), 1-2*(qx*qx+qy*qy)]
    for i in range(3): m[i][3] = position[i]
    return m, [qx, qy, qz, qw]


def inverse_rigid(m):
    out = identity()
    for i in range(3):
        for j in range(3): out[i][j] = m[j][i]
        out[i][3] = -sum(m[j][i]*m[j][3] for j in range(3))
    return [out[r][c] for c in range(4) for r in range(4)]


def canonical(name):
    match = re.fullmatch(r'v_weapon\.(Left|Right)_(Arm|Hand|Thumb_?0[123]|Index0[123]|Middle0[123]|Ring0[123]|Pinky0[123])', name)
    if not match: return name
    side = 'L' if match[1] == 'Left' else 'R'
    part = match[2].replace('_', '')
    if part == 'Arm': return 'arm_lower_' + side
    if part == 'Hand': return 'hand_' + side
    partmatch = re.fullmatch(r'(Thumb|Index|Middle|Ring|Pinky)0([123])', part)
    return f'finger_{partmatch[1].lower()}_{int(partmatch[2])-1}_{side}'


def convert(raw: bytes, output: Path):
    lines = raw.decode('utf-8').splitlines()
    def section(name):
        start = lines.index(name) + 1
        return lines[start:lines.index('end', start)]
    bones = []
    for line in section('nodes'):
        number, name, parent = shlex.split(line)
        if int(number) != len(bones): raise ValueError('non-contiguous bone indices')
        bones.append({'name': canonical(name), 'parent': int(parent)})
    skeleton = section('skeleton')
    if skeleton.pop(0).strip() != 'time 0': raise ValueError('expected a reference pose at time 0')
    if len(skeleton) != len(bones): raise ValueError('missing reference bone transforms')
    global_mats = []
    for line in skeleton:
        vals = line.split(); index = int(vals[0]); coords = list(map(float, vals[1:]))
        if index != len(global_mats) or len(coords) != 6: raise ValueError('invalid skeleton record')
        local, q = bone_transform(coords[:3], coords[3:])
        bones[index].update(translation=coords[:3], rotation=q)
        parent = bones[index]['parent']
        if parent >= index: raise ValueError('unexpected bone parent order')
        global_mats.append(local if parent < 0 else multiply(global_mats[parent], local))
    tri = section('triangles')
    if len(tri) % 4: raise ValueError('invalid triangle section')
    vertices, normals, uvs, joints, weights = [], [], [], [], []
    for i in range(0, len(tri), 4):
        for line in tri[i+1:i+4]:
            vals = line.split()
            vertices.append([float(v) for v in vals[1:4]])
            normals.append([float(v) for v in vals[4:7]])
            uvs.append([float(vals[7]), 1.0 - float(vals[8])])
            count = int(vals[9]) if len(vals) > 9 else 0
            pairs = [(int(vals[10+2*k]), float(vals[11+2*k])) for k in range(count)] if count else [(int(vals[0]), 1.0)]
            pairs.sort(key=lambda pair: pair[1], reverse=True)
            pairs = pairs[:4]; total = sum(w for _, w in pairs)
            if total <= 0 or any(j < 0 or j >= len(bones) for j, _ in pairs): raise ValueError('invalid skin weights')
            joints.append([p[0] for p in pairs] + [0]*(4-len(pairs)))
            weights.append([p[1]/total for p in pairs] + [0.0]*(4-len(pairs)))
    data = bytearray(); views = []; accessors = []
    def accessor(values, fmt, comp, typ, target=None, bounds=False):
        while len(data) % 4: data.append(0)
        offset = len(data)
        for value in values: data.extend(struct.pack('<' + fmt, *value))
        view = {'buffer': 0, 'byteOffset': offset, 'byteLength': len(data)-offset}
        if target: view['target'] = target
        views.append(view)
        item = {'bufferView': len(views)-1, 'componentType': comp, 'count': len(values), 'type': typ}
        if bounds:
            item['min'] = [min(v[i] for v in values) for i in range(3)]
            item['max'] = [max(v[i] for v in values) for i in range(3)]
        accessors.append(item); return len(accessors)-1
    pos = accessor(vertices, '3f', 5126, 'VEC3', 34962, True)
    nor = accessor(normals, '3f', 5126, 'VEC3', 34962)
    uv = accessor(uvs, '2f', 5126, 'VEC2', 34962)
    jnt = accessor(joints, '4H', 5123, 'VEC4', 34962)
    wgt = accessor(weights, '4f', 5126, 'VEC4', 34962)
    inv = accessor([inverse_rigid(m) for m in global_mats], '16f', 5126, 'MAT4')
    nodes = [{'name': b['name'], 'translation': b['translation'], 'rotation': b['rotation']} for b in bones]
    roots = []
    for i, bone in enumerate(bones):
        if bone['parent'] < 0: roots.append(i)
        else: nodes[bone['parent']].setdefault('children', []).append(i)
    nodes.append({'name': 'css_reference_arms', 'mesh': 0, 'skin': 0}); roots.append(len(nodes)-1)
    model = {'asset': {'version': '2.0', 'generator': 'CSS SMD diagnostic converter'}, 'scene': 0,
             'scenes': [{'nodes': roots}], 'nodes': nodes, 'buffers': [{'byteLength': len(data)}],
             'bufferViews': views, 'accessors': accessors, 'skins': [{'joints': list(range(len(bones))), 'inverseBindMatrices': inv}],
             'materials': [{'name': 'diagnostic_grey_no_original_texture', 'pbrMetallicRoughness': {'baseColorFactor': [0.35, 0.35, 0.35, 1], 'metallicFactor': 0, 'roughnessFactor': 0.8}, 'doubleSided': True}],
             'meshes': [{'primitives': [{'attributes': {'POSITION': pos, 'NORMAL': nor, 'TEXCOORD_0': uv, 'JOINTS_0': jnt, 'WEIGHTS_0': wgt}, 'material': 0}]}]}
    chunk = json.dumps(model, separators=(',', ':')).encode(); chunk += b' ' * (-len(chunk)%4)
    data.extend(b'\0' * (-len(data)%4))
    output.write_bytes(b'glTF' + struct.pack('<II', 2, 28+len(chunk)+len(data)) + struct.pack('<II', len(chunk), 0x4e4f534a) + chunk + struct.pack('<II', len(data), 0x004e4942) + data)
    return len(bones), len(vertices)//3
