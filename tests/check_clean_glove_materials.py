#!/usr/bin/env python3
"""Check hashes and material coverage of the fresh source bakes, not appearance."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    selection = json.loads((ROOT / 'data/clean_glove_finishes.json').read_text())
    result = json.loads((ROOT / 'data/clean_glove_materials.json').read_text())
    assert result['revision'] == selection['revision']
    assert {o['id'] for o in selection['finishes']} == set(result['finishes'])
    count = 0
    for option in selection['finishes']:
        finish = option['id']
        material_family = 'glove_motorcycle' if option['source_paint'].startswith('5033_') else 'glove_sporty'
        expected = {material_family + '_left', material_family + '_right'}
        assert set(result['finishes'][finish]) == expected
        for roles in result['finishes'][finish].values():
            assert set(roles) == {'albedo', 'normal', 'orm'}
            for item in roles.values():
                path = item['path']
                assert path.startswith('res://assets/textures/clean_gloves/' + finish + '/')
                data = (ROOT / path.removeprefix('res://')).read_bytes()
                assert data[:4] == b'RIFF' and data[8:12] == b'WEBP', path
                assert hashlib.sha256(data).hexdigest() == item['sha256'], path
                count += 1
    assert result['source_hashes']
    print(f'PASS {len(selection["finishes"])} original-source finishes; {count} maps with verified SHA-256')


if __name__ == '__main__': main()
