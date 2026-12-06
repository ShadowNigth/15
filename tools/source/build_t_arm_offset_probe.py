#!/usr/bin/env python3
"""Create diagnostic T-arm variants retracted along the forearm axis."""
import argparse,json,struct
from pathlib import Path
import numpy as np
from tools.source.refine_weapon_animations import read_glb
from tools.source.build_sport_gloves import _accessor,_target
ROOT=Path(__file__).resolve().parents[2]

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('output',type=Path);p.add_argument('--offset',type=float,required=True);a=p.parse_args()
 if not 0<=a.offset<=.08: raise ValueError('offset out of diagnostic range')
 source=ROOT/'assets/models/archi_sleeves/t_wrist'; a.output.mkdir(parents=True,exist_ok=True)
 for file in sorted(source.glob('*.glb')):
  d,b=read_glb(str(file)); out=bytearray(b); names,G,_=_target(d,b); joints=d['skins'][0]['joints']
  for prim in d['meshes'][0]['primitives']:
   attrs=prim['attributes']; points=_accessor(d,b,attrs['POSITION']); bones=_accessor(d,b,attrs['JOINTS_0'])[:,0]
   for side in 'lr':
    bone=names['v_weapon.bip01_'+side+'_foretwist']; hand=names['v_weapon.bip01_'+side+'_hand'];axis=G[hand][:3,3]-G[bone][:3,3];axis/=np.linalg.norm(axis)
    mask=bones==joints.index(bone);points[mask]-=a.offset*axis
   ac=d['accessors'][attrs['POSITION']];view=d['bufferViews'][ac['bufferView']];offset=view.get('byteOffset',0)+ac.get('byteOffset',0)
   if view.get('byteStride',12)!=12:raise ValueError('nonpacked position')
   out[offset:offset+points.nbytes]=points.tobytes()
  chunk=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode();chunk+=b' '*(-len(chunk)%4);out+=b'\0'*(-len(out)%4)
  data=struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(out))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(out),0x004e4942)+out
  (a.output/file.name).write_bytes(data)
 (a.output/'bare_arm_133.png').write_bytes((source/'bare_arm_133.png').read_bytes())
 print('Generated',len(list(a.output.glob('*.glb'))),'arm offset models')
if __name__=='__main__':main()
