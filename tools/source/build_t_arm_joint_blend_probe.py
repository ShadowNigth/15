#!/usr/bin/env python3
"""Blend wrist to hand joint, retaining original forearm width; diagnostic only."""
import argparse,json,struct
from pathlib import Path
import numpy as np
from tools.source.refine_weapon_animations import read_glb
from tools.source.build_sport_gloves import _accessor,_target
ROOT=Path(__file__).resolve().parents[2]

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('output',type=Path);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
 src=ROOT/'assets/models/archi_sleeves/t_wrist'; alternative=ROOT/'assets/models/archi_sleeves/t_armhand'
 for file in sorted(src.glob('*.glb')):
  d,b=read_glb(str(file)); c,b1=read_glb(str(alternative/file.name)); out=bytearray(b); names,G,_=_target(d,b); joints=d['skins'][0]['joints']
  for pr,cp in zip(d['meshes'][0]['primitives'],c['meshes'][0]['primitives']):
   if not np.array_equal(_accessor(d,b,pr['indices']),_accessor(c,b1,cp['indices'])):raise ValueError('topology mismatch '+file.name)
   attrs=pr['attributes']; other=cp['attributes']; positions=_accessor(d,b,attrs['POSITION']); bones=_accessor(d,b,attrs['JOINTS_0']); next_bones=_accessor(c,b1,other['JOINTS_0']); factor=np.zeros(len(positions),dtype=np.float32)
   for side in 'lr':
    fore=names['v_weapon.bip01_'+side+'_foretwist'];hand=names['v_weapon.bip01_'+side+'_hand'];axis=G[hand][:3,3]-G[fore][:3,3];axis/=np.linalg.norm(axis); mask=bones[:,0]==joints.index(fore)
    dist=(positions[mask]-G[hand][:3,3])@axis
    weight=np.clip((dist+.22)/.18,0,1);weight=weight*weight*(3-2*weight);factor[mask]=weight
   mask=factor>0
   for name in ('POSITION','NORMAL','JOINTS_0','WEIGHTS_0'):
    ac=d['accessors'][attrs[name]];view=d['bufferViews'][ac['bufferView']];arr=_accessor(d,b,attrs[name])
    if name in ('POSITION','NORMAL'):
     target=_accessor(c,b1,other[name]);arr[mask]=arr[mask]*(1-factor[mask,None])+target[mask]*factor[mask,None]
     if name=='NORMAL':arr[mask]/=np.maximum(np.linalg.norm(arr[mask],axis=1)[:,None],1e-8)
     if name=='POSITION':ac['min']=arr.min(axis=0).tolist();ac['max']=arr.max(axis=0).tolist()
    elif name=='JOINTS_0':arr[mask,1]=next_bones[mask,0]
    else:arr[mask,0]=1-factor[mask];arr[mask,1]=factor[mask]
    offset=view.get('byteOffset',0)+ac.get('byteOffset',0)
    if view.get('byteStride',arr.dtype.itemsize*arr.shape[1])!=arr.dtype.itemsize*arr.shape[1]:raise ValueError('nonpacked arrays')
    out[offset:offset+arr.nbytes]=arr.tobytes()
  chunk=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode();chunk+=b' '*(-len(chunk)%4);out+=b'\0'*(-len(out)%4)
  data=struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(out))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(out),0x004e4942)+out
  (a.output/file.name).write_bytes(data)
 (a.output/'bare_arm_133.png').write_bytes((src/'bare_arm_133.png').read_bytes())
 print('Generated',len(list(a.output.glob('*.glb'))),'joint-blended arm variants')
if __name__=='__main__':main()
