#!/usr/bin/env python3
"""Re-bake pinned original glove paints, without touching the game catalog.

Requires gh, numpy, Pillow, and npm ci --prefix tools/source/cosmetics.
Generated assets remain separate from the active implementation.
"""
import concurrent.futures
import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CACHE = ROOT / '.cache/clean-glove-paint'
PUBLIC = 'packages/assets/public/'
REVISION = 'fb970df0ee8175d9b212d310f6a928f9f61014f2'
OUTPUT = ROOT / 'assets/textures/clean_gloves'


def fetch(path):
    if path.startswith('/') or '..' in Path(path).parts:
        raise ValueError(f'invalid source path {path}')
    result = CACHE / path
    if not result.exists():
        result.parent.mkdir(parents=True, exist_ok=True)
        temp = result.with_name(result.name + '.tmp')
        with temp.open('wb') as target:
            subprocess.run(['gh', 'api', '-H', 'Accept: application/vnd.github.raw+json',
                            f'repos/3kh0/cs2go/contents/{path}?ref={REVISION}'], cwd=ROOT, stdout=target, check=True)
        temp.replace(result)
    return result


def paths(value, out):
    if isinstance(value, str) and value.startswith('/skins/'):
        out.add(PUBLIC + value[1:])
    elif isinstance(value, dict):
        for v in value.values(): paths(v, out)
    elif isinstance(value, list):
        for v in value: paths(v, out)


def read_pixels(base, maps, name, size):
    raw = (base / maps[name]).read_bytes()
    width = int((len(raw) // 4) ** .5)
    if width * width * 4 != len(raw): raise ValueError(f'Unexpected dimensions in {name}')
    image = Image.frombytes('RGBA', (width, width), raw)
    if width != size: image = image.resize((size, size), Image.Resampling.LANCZOS)
    return np.asarray(image)


def export_finish(option):
    base = CACHE / 'baked' / option['id']
    target = OUTPUT / option['id']
    target.mkdir(parents=True, exist_ok=True)
    output = {}
    for row in json.loads((base / 'manifest.json').read_text()):
        material = row['material'].split('/')[-1].removesuffix('.vmat')
        if not material.startswith(('glove_sporty_', 'glove_motorcycle_')): continue
        maps = row['maps']
        color = read_pixels(base, maps, 'g_tColor', 1024)
        normal = read_pixels(base, maps, 'g_tNormal', 512)
        xy = normal[:, :, :2].astype(float) / 127.5 - 1.0
        z = ((np.sqrt(np.maximum(0.0, 1.0 - (xy * xy).sum(2))) * .5 + .5) * 255).astype('uint8')
        normal_rgb = np.dstack([normal[:, :, 0], normal[:, :, 1], z])
        orm = np.dstack([read_pixels(base, maps, 'g_tAmbientOcclusion', 512)[:, :, 0],
                         normal[:, :, 2], read_pixels(base, maps, 'g_tMetalness', 512)[:, :, 0]])
        result = {}
        for key, suffix, pixels in [('albedo', '', color[:, :, :3]), ('normal', '_normal', normal_rgb), ('orm', '_orm', orm)]:
            dest = target / (material + suffix + '.webp')
            Image.fromarray(pixels).save(dest, format='WEBP', lossless=True)
            result[key] = {'path': 'res://' + dest.relative_to(ROOT).as_posix(),
                           'sha256': hashlib.sha256(dest.read_bytes()).hexdigest()}
        output[material] = result
    if len(output) != 2: raise ValueError(f"{option['id']}: expected two hands, got {list(output)}")
    return output


def main():
    manifest = json.loads((ROOT / 'data/clean_glove_finishes.json').read_text())
    if manifest['revision'] != REVISION: raise ValueError('Unexpected source revision')
    options = manifest['finishes']
    paint_ids = sorted({o['source_paint'] for o in options})
    assets = {'apps/game/src/skin-baker.ts', 'apps/game/src/skin-paint.ts'}
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        paint_files = list(pool.map(lambda i: fetch(PUBLIC + 'skins/gloves/paints/' + i + '.json'), paint_ids))
    for path in paint_files:
        paths(json.loads(path.read_text()), assets)
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(fetch, sorted(assets)))
    source_hashes = {}
    for path in sorted(assets | {PUBLIC + 'skins/gloves/paints/' + i + '.json' for i in paint_ids}):
        source_hashes[path] = hashlib.sha256((CACHE / path).read_bytes()).hexdigest()
    # Release WebGPU resources between batches to keep peak memory bounded.
    for start in range(0, len(options), 4):
        batch = options[start:start + 4]
        jobs = [{'id': o['id'], 'paint': 'skins/gloves/paints/' + o['source_paint'] + '.json',
                 'seed': o['seed'], 'wear': o['wear']} for o in batch]
        (CACHE / 'bake-jobs.json').write_text(json.dumps(jobs))
        subprocess.run(['node', 'tools/source/cosmetics/bake.mjs', str(CACHE)], cwd=ROOT, check=True)
    finishes = {o['id']: export_finish(o) for o in options}
    result = {'source': manifest['source'], 'revision': REVISION, 'source_hashes': source_hashes, 'finishes': finishes}
    (ROOT / 'data/clean_glove_materials.json').write_text(json.dumps(result, indent=2) + '\n')
    print(f'PASS {len(finishes)} original-source finishes, {sum(len(v) * 3 for v in finishes.values())} maps', flush=True)


if __name__ == '__main__': main()
