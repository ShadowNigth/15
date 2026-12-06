#!/usr/bin/env python3
"""Experimental T-arm wrist taper, leaving the forearm and skin weights unchanged."""
import argparse, json, struct
from pathlib import Path
import numpy as np
from tools.source.refine_weapon_animations import read_glb
from tools.source.build_sport_gloves import _accessor, _target
ROOT=Path(__file__).resolve().parents[2]

def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('output',type=Path); p.add_argument('--scale',type=float,default=.7); a=p.parse_args()
    if not .5 <= a.scale <= 1: raise ValueError('invalid scale')
    a.output.mkdir(parents=True,exist_ok=True)
    src=ROOT/'assets/models/archi_sleeves/t_wrist'
    for file in sorted(src.glob('*.glb')):
        d,b=read_glb(str(file)); out=bytearray(b); names,G,_=_target(d,b); joints=d['skins'][0]['joints']
        for prim in d['meshes'][0]['primitives']:
            attrs=prim['attributes']; points=_accessor(d,b,attrs['POSITION']); bones=_accessor(d,b,attrs['JOINTS_0'])[:,0]
            for side in 'lr':
                bone=names['v_weapon.bip01_'+side+'_foretwist']; hand=names['v_weapon.bip01_'+side+'_hand']; idx=joints.index(bone)
                mask=bones==idx; origin=G[bone][:3,3]; wrist=G[hand][:3,3]; axis=wrist-origin; axis/=np.linalg.norm(axis)
                local=points[mask]-origin; axial=local@axis; radius=local-axial[:,None]*axis
                dist=(points[mask]-wrist)@axis
                influence=np.clip((dist+.20)/.14,0,1); influence=influence*influence*(3-2*influence)
                points[mask]=origin+axial[:,None]*axis+radius*(1-(1-a.scale)*influence)[:,None]
            ac=d['accessors'][attrs['POSITION']]; view=d['bufferViews'][ac['bufferView']]; offset=view.get('byteOffset',0)+ac.get('byteOffset',0)
            if view.get('byteStride',12)!=12: raise ValueError('nonpacked position')
            out[offset:offset+points.nbytes]=points.tobytes()
        chunk=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode();chunk+=b' '*(-len(chunk)%4);out+=b'\0'*(-len(out)%4)
        data=struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(out))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(out),0x004e4942)+out
        (a.output/file.name).write_bytes(data)
    (a.output/'bare_arm_133.png').write_bytes((src/'bare_arm_133.png').read_bytes())
    print('Generated',len(list(a.output.glob('*.glb'))),'tapered arms')
if __name__=='__main__': main()
