#!/usr/bin/env python3
"""Append a separately verified sleeve pack without recompressing unrelated assets.

Run `python tools/pak.py pack --root STAGING` on a staging root containing only
assets/models/archi_sleeves first. Do not use this to replace existing entries;
for subsequent changes do a full normal `tools/pak.py pack` instead.
"""
import argparse
import copy
import hashlib
import os
import shutil
from pathlib import Path
from tools import pak

ROOT = Path(__file__).resolve().parents[2]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('staging', type=Path)
    args = p.parse_args()
    old = pak.load_index(str(ROOT))
    add = pak.load_index(str(args.staging))
    if old is None or add is None: raise ValueError('both pack indexes must exist')
    if not add['files'] or any(not x.startswith('models/archi_sleeves/') for x in add['files']):
        raise ValueError('staging must contain only archi sleeve files')
    if set(old['files']) & set(add['files']): raise ValueError('existing entries must not be replaced')
    if pak.deep_verify(add, str(args.staging / 'packs'), 2, True): raise ValueError('staged pack failed verification')
    combined = copy.deepcopy(old)
    part_offset, block_offset = len(old['parts']), len(old['blocks'])
    serial = 0
    for part in add['parts']:
        while (ROOT / 'packs' / f'archi_sleeves_{serial:03d}.pak').exists(): serial += 1
        name = f'archi_sleeves_{serial:03d}.pak'
        serial += 1
        dst = ROOT / 'packs' / name
        if dst.exists(): raise ValueError(f'archive already exists: {dst}')
        source = args.staging / 'packs' / part['name']
        if hashlib.sha256(source.read_bytes()).hexdigest() != part['sha256']: raise ValueError('part hash mismatch')
        shutil.copyfile(source, dst)
        entry = copy.deepcopy(part)
        entry['name'] = name
        combined['parts'].append(entry)
    for entry in add['blocks']:
        entry = list(entry)
        entry[0] += part_offset
        combined['blocks'].append(entry)
    for path, entry in add['files'].items():
        entry = copy.deepcopy(entry)
        for i in range(0, len(entry['extents']), 3): entry['extents'][i] += block_offset
        combined['files'][path] = entry
    # Validate the complete staged entries against the assembled archives before
    # replacing the existing index. Previous files and parts remain unchanged.
    if pak.deep_verify({'files': {p: combined['files'][p] for p in add['files']},
                        'parts': combined['parts'], 'blocks': combined['blocks']}, str(ROOT / 'packs'), 2, True):
        raise ValueError('combined pack failed verification')
    pak.save_index(str(ROOT), combined)
    pak.write_contents(str(ROOT), combined)
    print(f'Added {len(add["files"])} verified sleeve files in {len(add["parts"])} parts')

if __name__ == '__main__': main()
