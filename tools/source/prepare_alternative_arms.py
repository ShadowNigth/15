#!/usr/bin/env python3
"""Fetch pinned third-party arm samples for isolated, non-shipping visual QA.

Sources are not installed into the game. Model licensing is discussed in the
review documentation. The GLB node rename only creates a diagnostic mapping;
matching names alone does not establish anatomical/animation compatibility.
"""
import importlib.util
import json
import re
import struct
import subprocess
from pathlib import Path

SOURCES = {
    'gdquest': ('gdquest-demos/godot-4-FPS-arms', '07cd2d7315a758d00f679c027c9e9aaa63183165'),
    'wrad': ('wwwriks/wrad-arms', 'be023c46705bf8571e9ab97dbd3e71d2f18f8473'),
    'cs2_sport': ('goribby/CS2-MultiRig', 'c6367aade639b5e12594a4a4562562f30000c17f'),
}

def canonical(name, variant):
    if variant == 'gdquest':
        side_match = re.fullmatch(r'DEF-(.*)\.([LR])', name)
        if not side_match: return name
        part, side = side_match.groups()
        bones = {'hand':'hand', 'forearm':'arm_lower', 'upper_arm':'arm_upper'}
        if part in bones: return bones[part] + '_' + side
        match = re.fullmatch(r'(?:f_)?(thumb|index|middle|ring|pinky)\.0([123])', part)
        if match: return f'finger_{match[1]}_{int(match[2])-1}_{side}'
    elif variant == 'wrad':
        side_match = re.fullmatch(r'(.*)\.([lr])', name)
        if not side_match: return name
        part, side = side_match.groups(); side = side.upper()
        bones = {'wrist':'hand', 'forearm':'arm_lower', 'bicep':'arm_upper'}
        if part in bones: return bones[part] + '_' + side
        match = re.fullmatch(r'finger_(thumb|index|middle|ring|pinky)([123])', part)
        if match: return f'finger_{match[1]}_{int(match[2])-1}_{side}'
    elif variant == 'cs2_sport':
        if re.fullmatch(r'(?:finger_(?:thumb|index|middle|ring|pinky)_[012]|hand|arm_lower|arm_upper)_[lr]', name):
            return name[:-1] + name[-1].upper()
    return name

def prepare(destination: Path):
    destination.mkdir(parents=True, exist_ok=True)
    for variant, (repo, sha) in SOURCES.items():
        raw = subprocess.check_output(['gh', 'api', '-H', 'Accept: application/vnd.github.raw+json', f'repos/{repo}/git/blobs/{sha}'])
        if raw[:4] != b'glTF' or len(raw) < 20: raise ValueError(f'{variant}: not a GLB')
        size, kind = struct.unpack_from('<II', raw, 12)
        if kind != 0x4e4f534a: raise ValueError(f'{variant}: missing JSON chunk')
        gltf = json.loads(raw[20:20+size])
        for node in gltf['nodes']:
            if 'name' in node: node['name'] = canonical(node['name'], variant)
        chunk = json.dumps(gltf, separators=(',', ':'), ensure_ascii=False).encode()
        chunk += b' ' * (-len(chunk) % 4)
        rest = raw[20+size:]
        output = b'glTF' + struct.pack('<II', 2, 20 + len(chunk) + len(rest)) + struct.pack('<II', len(chunk), kind) + chunk + rest
        (destination / (variant + '.glb')).write_bytes(output)

    # CSS reference is Source SMD, not GLB: convert into a neutral-material
    # temporary model; this does not import external Valve textures.
    raw = subprocess.check_output(['gh', 'api', '-H', 'Accept: application/vnd.github.raw+json', 'repos/Blixibon/css_weapons_in_hl2/git/blobs/3070839fe89b55db963681046735a886d8a3d0e5'])
    spec = importlib.util.spec_from_file_location('css_arm_converter', Path(__file__).with_name('convert_css_arm_smd.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.convert(raw, destination / 'css.glb')
