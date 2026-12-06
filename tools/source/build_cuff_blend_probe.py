#!/usr/bin/env python3
"""Experimental blend between original and hand-bound wrist vertices, without changing fingers."""
import argparse, json, struct
from pathlib import Path
import numpy as np
from tools.source.build_sport_gloves import _source_rig, _build_model, _accessor
from tools.source.refine_weapon_animations import read_glb
ROOT = Path(__file__).resolve().parents[2]

def main():
    p=argparse.ArgumentParser(description=__doc__); p.add_argument('source',type=Path); p.add_argument('output',type=Path); p.add_argument('--blend',type=float,default=0.5)
    a=p.parse_args()
    if not 0 < a.blend < 1: raise ValueError('blend must be between 0 and 1')
    refs,rig,inverse=_source_rig(a.source); names={n.lower():i for i,n in enumerate(rig.names)}
    for ref in refs:
        for _,tri in ref['triangles']:
            for i,(bone,pos,n,uv,links) in enumerate(tri):
                name=rig.names[bone].lower()
                if name.endswith('_foretwist'): bone=names[name[:-10]+'_hand']
                tri[i]=(bone,pos,n,uv,[(bone,1.0)])
    a.output.mkdir(parents=True,exist_ok=True)
    for model in ('v_knife',):
        try:
            new,_=_build_model(ROOT/'assets/models/weapons'/f'{model}.glb',refs,rig,inverse,False)
        except AssertionError as e:
            if 'inward glove faces' not in str(e): raise
            import copy
            flipped=copy.deepcopy(refs)
            for ref in flipped: ref['triangles']=[(m,[v[0],v[2],v[1]]) for m,v in ref['triangles']]
            new,_=_build_model(ROOT/'assets/models/weapons'/f'{model}.glb',flipped,rig,inverse,False)
        tmp=a.output/'candidate.glb';tmp.write_bytes(new)
        orig,b0=read_glb(str(ROOT/'assets/models/sport_gloves'/f'{model}.glb'))
        cand,b1=read_glb(str(tmp)); binary=bytearray(b0); changed=0
        for old,newp in zip(orig['meshes'][0]['primitives'],cand['meshes'][0]['primitives']):
            if not np.array_equal(_accessor(orig,b0,old['indices']),_accessor(cand,b1,newp['indices'])): raise ValueError('topology differs')
            attrs=old['attributes']; attrs2=newp['attributes']
            j0=_accessor(orig,b0,attrs['JOINTS_0']); j1=_accessor(cand,b1,attrs2['JOINTS_0']); mask=j0[:,0]!=j1[:,0]; changed+=int(mask.sum())
            for name in ('POSITION','NORMAL','JOINTS_0','WEIGHTS_0'):
                index=attrs[name]; ac=orig['accessors'][index]; view=orig['bufferViews'][ac['bufferView']]
                arr=_accessor(orig,b0,index)
                if name in ('POSITION','NORMAL'):
                    other=_accessor(cand,b1,attrs2[name]); arr[mask]=(1-a.blend)*arr[mask]+a.blend*other[mask]
                    if name=='NORMAL': arr[mask]/=np.maximum(np.linalg.norm(arr[mask],axis=1)[:,None],1e-8)
                elif name=='JOINTS_0': arr[mask,1]=j1[mask,0]
                else: arr[mask,0]=1-a.blend; arr[mask,1]=a.blend
                offset=view.get('byteOffset',0)+ac.get('byteOffset',0)
                if view.get('byteStride',arr.dtype.itemsize*arr.shape[1])!=arr.dtype.itemsize*arr.shape[1]: raise ValueError('stride')
                binary[offset:offset+arr.nbytes]=arr.tobytes()
        chunk=json.dumps(orig,separators=(',',':'),ensure_ascii=False).encode();chunk+=b' '*(-len(chunk)%4); binary+=b'\0'*(-len(binary)%4)
        out=struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(binary))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(binary),0x004e4942)+binary
        (a.output/f'{model}.glb').write_bytes(out);print(model, 'blended wrist vertices:',changed)
    tmp.unlink()
if __name__=='__main__': main()
