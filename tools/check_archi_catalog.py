#!/usr/bin/env python3
"""Check packed/loose Archi coverage without claiming visual correctness."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]

def main():
    weapons = json.loads((ROOT / 'data/weapons.json').read_text())['weapons']
    knives = json.loads((ROOT / 'data/knife_models.json').read_text())['options']
    gloves = json.loads((ROOT / 'data/sport_gloves.json').read_text())
    weapon_models = {v['v_model'] for v in weapons.values()}
    knife_models = {v['v_model'] for v in knives}
    expected_gloves = set(gloves['models'])
    errors = []
    def check(path):
        p = ROOT / path.removeprefix('res://')
        if not p.is_file() or p.stat().st_size == 0: errors.append(path)
    if weapon_models != expected_gloves: errors.append('sport_gloves.json models do not match weapons.json')
    for model in weapon_models: check('assets/models/sport_gloves/' + model + '.glb')
    for model in weapon_models | knife_models: check('assets/models/archi_sleeves/t_armhand/' + model + '.glb')
    for model in weapon_models - {'v_ak47'}: check('assets/models/archi_sleeves/glove_hand_all/' + model + '.glb')
    check('assets/models/archi_sleeves/t_armhand/bare_arm_133.png')
    finishes = 0
    for option in gloves['options']:
        textures = option.get('textures', {})
        if not textures: continue  # Other families keep their own path.
        finishes += 1
        for side in ('l', 'r'):
            for idx in range(5):
                key = f'sport_glove_{side}_{idx}'
                if key not in textures: errors.append(option['id'] + ': missing ' + key)
                else: check(textures[key])
    print(f'ARCHI CATALOG AUDIT: {len(weapon_models)} weapon gloves, {len(weapon_models | knife_models)} sleeve models, {finishes} Sport finishes; {len(errors)} errors')
    for error in errors[:30]: print('ERROR:', error)
    if errors: raise SystemExit(1)

if __name__ == '__main__': main()
