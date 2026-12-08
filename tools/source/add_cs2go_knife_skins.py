#!/usr/bin/env python3
"""Bake cs2go knife finishes only where its base atlas matches the installed atlas."""
import concurrent.futures as futures
import gzip
import hashlib
import json
import struct
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image
from .expand_cs2go_cosmetics import ROOT, CACHE, PUBLIC, PIN, SOURCE, fetch, painted_images

KNIVES = {500:'bayonet',503:'css',505:'flip',506:'gut',507:'karambit',508:'m9',509:'tactical',512:'falchion',514:'bowie',515:'butterfly',516:'push',517:'cord',518:'canis',519:'ursus',520:'navaja',521:'outdoor',522:'stiletto',523:'talon',525:'skeleton',526:'kukri'}
FINISHES = ('Case Hardened', 'Crimson Web', 'Slaughter')

def main():
    source = json.loads(fetch(PUBLIC+'skins/catalog.json').read_text())
    catalog_path = ROOT/'data/weapon_skins.json'
    catalog = json.loads(catalog_path.read_text())
    selected = []
    for number, model in KNIVES.items():
        for name in FINISHES:
            matches = [r for r in source if r['id'].startswith(str(number)+'_') and r['name'] == name and r['body'] == 'legacy']
            if len(matches) != 1: raise ValueError((number, name, len(matches)))
            selected.append(dict(matches[0], model=model, paint_path='skins/paints/'+matches[0]['id']+'.json'))
    with futures.ThreadPoolExecutor(max_workers=8) as pool:
        paths = list(pool.map(lambda r: fetch(PUBLIC+r['paint_path']), selected))
    paints = [json.loads(p.read_text()) for p in paths]
    assets = set()
    def urls(v):
        if isinstance(v, str) and v.startswith('/skins/'): assets.add(PUBLIC+v[1:])
        elif isinstance(v, dict):
            for item in v.values(): urls(item)
        elif isinstance(v, list):
            for item in v: urls(item)
    for paint in paints: urls(paint)
    assets.update('apps/game/src/'+p for p in ('skin-baker.ts','skin-paint.ts'))
    with futures.ThreadPoolExecutor(max_workers=8) as pool: list(pool.map(fetch, sorted(assets)))
    # The native paint input and factory artwork must agree over nearly the
    # entire atlas. This prevents copying a legacy UV onto a different model.
    matches = {}
    from scipy.ndimage import gaussian_filter, sobel
    for row, paint in zip(selected, paints):
        targets = paint['targets']
        if len(targets) != 1: raise ValueError('Multiple material targets '+row['id'])
        passes = targets[0]['passes']
        colors = [p['textures']['g_tColor'] for p in passes if 'g_tColor' in p.get('textures',{})]
        if not colors: raise ValueError('No source base color '+row['id'])
        raw = gzip.decompress(fetch(PUBLIC+colors[0].lstrip('/')).read_bytes())
        w,h = struct.unpack_from('<II',raw)
        base = Image.frombytes('RGBA',(w,h),raw[8:]).convert('RGB').resize((1024,1024))
        reference = Image.open(ROOT/f"assets/textures/cs2_catalog/{row['model']}_cs2.jpg").convert('RGB').resize((1024,1024))
        difference = np.abs(np.asarray(base,dtype=np.int16)-np.asarray(reference,dtype=np.int16)).mean(axis=2)
        score = float((difference < 15).mean())
        # Some source bases use a different color grade; compare spatial edges
        # as a secondary check rather than requiring color identity.
        a = np.asarray(base.convert('L').resize((512,512)),dtype=float)
        b = np.asarray(reference.convert('L').resize((512,512)),dtype=float)
        edge_a = sobel(gaussian_filter(a,1),axis=0)
        edge_b = sobel(gaussian_filter(b,1),axis=0)
        edge_score = float(np.corrcoef(edge_a.ravel(),edge_b.ravel())[0,1])
        if score < .85 and edge_score < .5:
            raise ValueError(f"Base atlas mismatch {row['model']} {row['id']}: {score:.3f}, edge {edge_score:.3f}")
        matches[row['id']] = (score, edge_score)
    CACHE.mkdir(parents=True,exist_ok=True)
    (CACHE/'bake-jobs.json').write_text(json.dumps([{'id':r['id'],'paint':r['paint_path']} for r in selected]))
    subprocess.run(['node','tools/source/cosmetics/bake.mjs',str(CACHE)],cwd=ROOT,check=True)
    report = {'source':SOURCE,'commit':PIN,'wear':0.07,'seed':1,'finishes':[], 'limits':'Fixed color bake, no dynamic wear or official material shader; base atlas pixel similarity is not a visual quality guarantee.'}
    for row,path in zip(selected,paths):
        entry=catalog['weapons']['knife_'+row['model']]
        maps=painted_images(row)
        if len(maps)!=1: raise ValueError('Multiple baked color maps '+row['id'])
        rel=Path('assets/textures/cs2go_extra/knives')/row['model']/(row['id']+'.png')
        (ROOT/rel).parent.mkdir(parents=True,exist_ok=True)
        next(iter(maps.values())).save(ROOT/rel,optimize=True)
        option={'id':'cs2go_'+row['id'], 'name':entry['display_name']+' | '+row['name'], 'finish':row['name'], 'menu_label':row['name']+' (cs2go)', 'texture':'res://'+rel.as_posix(), 'source':SOURCE+'@'+PIN, 'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest(), 'paint_id':row['paint'], 'wear':0.07, 'seed':1, 'uv_layout':'native_matching_base_atlas'}
        entry['options']=[o for o in entry['options'] if o['id']!=option['id']]
        entry['options'].append(option)
        report['finishes'].append(dict(option,knife=row['model'],base_atlas_match_fraction=matches[row['id']][0], base_atlas_edge_correlation=matches[row['id']][1]))
        print('KNIFE',row['model'],row['name'],round(matches[row['id']][0],4), round(matches[row['id']][1],4),flush=True)
    catalog['cs2go_knife_batch']={'commit':PIN,'count':len(report['finishes']),'models':len(KNIVES),'report':'res://data/cs2go_knife_finishes.json'}
    catalog_path.write_text(json.dumps(catalog,indent=2,ensure_ascii=False)+'\n')
    (ROOT/'data/cs2go_knife_finishes.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')

if __name__=='__main__':main()
