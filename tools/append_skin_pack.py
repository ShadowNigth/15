#!/usr/bin/env python3
"""Append new cs2go_extra PNGs to the existing packs without rewriting old parts.

Run after the source conversion and unpacking assets. Existing files are never
replaced; use the normal full pack command for edits to already packed files.
"""
import hashlib
import struct
from pathlib import Path
import pak

root = Path(__file__).resolve().parents[1]
idx = pak.load_index(str(root))
if idx is None:
    raise SystemExit('Missing pack index')
base = root / 'assets'
paths = sorted((base / 'textures/cs2go_extra').rglob('*.png'))
new = [p for p in paths if p.relative_to(base).as_posix() not in idx['files']]
for p in paths:
    rel = p.relative_to(base).as_posix()
    if rel in idx['files'] and hashlib.sha256(p.read_bytes()).hexdigest() != idx['files'][rel]['sha256']:
        raise SystemExit(f'Existing packed file changed: {rel}; use full pack')
if not new:
    raise SystemExit('No new PNGs to append')
name = 'textures_cs2go_extra_%03d.pak' % sum(p['archive'] == 'textures_cs2go_extra' for p in idx['parts'])
part_path = root / 'packs' / name
if part_path.exists():
    raise SystemExit(f'Unexpected existing part {name}')
if sum(p.stat().st_size for p in new) + pak.PART_HEADER > pak.PART_MAX:
    raise SystemExit('New files exceed one pack part; use the normal full pack command')
part_number = len(idx['parts'])
with part_path.open('wb') as out:
    out.write(pak.PART_MAGIC + struct.pack('<II', pak.FORMAT_VERSION, 0))
    for p in new:
        data = p.read_bytes()
        pos = out.tell()
        out.write(data)
        block = len(idx['blocks'])
        idx['blocks'].append([part_number, pos, len(data), len(data), 'raw', 0])
        idx['files'][p.relative_to(base).as_posix()] = {
            'archive': 'textures_cs2go_extra', 'size': len(data),
            'sha256': hashlib.sha256(data).hexdigest(), 'extents': [block, 0, len(data)]}
data = part_path.read_bytes()
idx['parts'].append({'name': name, 'archive': 'textures_cs2go_extra', 'size': len(data),
                     'sha256': hashlib.sha256(data).hexdigest()})
pak.save_index(str(root), idx)
pak.write_contents(str(root), idx)
pak.save_state(str(root), idx)
print(f'Appended {len(new)} files in {name}')
