#!/usr/bin/env python3
"""Download pinned CS2Go sources, decode, extract, and verify clean first-person models.

Requires gh, Node, and npm ci --prefix tools/source/modern_agents.
Output assets are ignored and must be packaged separately for distribution.
"""
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CACHE = ROOT / '.cache/glove-clean-sources'
MANIFEST = ROOT / 'data/glove_rebuild_sources.json'


def main():
    manifest = json.loads(MANIFEST.read_text())
    revision = manifest['revision']
    for item in manifest['models']:
        kind, ident = item['kind'], item['id']
        original = CACHE / 'original' / (f'gloves_agents_{ident}.glb' if kind == 'agent' else f'gloves_{ident}.glb')
        decoded = CACHE / 'decoded' / original.name
        output = ROOT / 'assets/models/clean_arms' / kind / (ident + '.glb')
        for folder in (original.parent, decoded.parent, output.parent): folder.mkdir(parents=True, exist_ok=True)
        if not original.exists():
            temp = original.with_suffix('.tmp')
            with temp.open('wb') as f:
                subprocess.run(['gh', 'api', '-H', 'Accept: application/vnd.github.raw+json',
                                f"repos/3kh0/cs2go/contents/{item['path']}?ref={revision}"], cwd=ROOT, stdout=f, check=True)
            temp.replace(original)
        if hashlib.sha256(original.read_bytes()).hexdigest() != item['sha256']:
            raise ValueError(f'Source SHA-256 mismatch: {original}')
        if not decoded.exists():
            subprocess.run(['node', 'tools/source/modern_agents/decode.mjs', str(original), str(decoded)], cwd=ROOT, check=True)
        subprocess.run(['node', 'tools/source/modern_agents/extract_clean_first_person.mjs', str(decoded), str(output), kind], cwd=ROOT, check=True)
        subprocess.run(['node', 'tools/source/modern_agents/verify_clean_first_person.mjs', str(decoded), str(output), kind], cwd=ROOT, check=True)
    print(f'PASS {len(manifest["models"])} pinned sources; no runtime integration implied', flush=True)


if __name__ == '__main__': main()
