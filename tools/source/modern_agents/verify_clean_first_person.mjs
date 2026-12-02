// Compare all decoded primitive attributes/indices and skin data bit-for-bit.
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import crypto from 'node:crypto';
const [before, after, kind] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const a = await io.read(before), b = await io.read(after);
function digest(accessor) {
 if (!accessor) return null;
 const data = accessor.getArray();
 return [accessor.getType(),accessor.getComponentType(),accessor.getNormalized(),accessor.getCount(),crypto.createHash('sha256').update(Buffer.from(data.buffer,data.byteOffset,data.byteLength)).digest('hex')];
}
function describe(node) {
 const mesh = node.getMesh(), skin = node.getSkin();
 if (!mesh || !skin) throw Error('mesh or skin missing: '+node.getName());
 return {name:node.getName(),joints:skin.listJoints().map(x=>x.getName()),inverse:digest(skin.getInverseBindMatrices()), primitives:mesh.listPrimitives().map(p=>({mode:p.getMode(),material:p.getMaterial()?.getName(),indices:digest(p.getIndices()),attributes:Object.fromEntries(p.listSemantics().sort().map(s=>[s,digest(p.getAttribute(s))]))}))};
}
function selected(doc) {
 return doc.getRoot().listNodes().filter(n=>n.getMesh() && (kind==='glove' ? n.getName().endsWith('.viewmodel') : n.getName().startsWith('agent_hands_firstperson_') || n.getName().startsWith('agent_sleeves_firstperson_'))).map(describe).sort((x,y)=>x.name.localeCompare(y.name));
}
const original=selected(a), extracted=selected(b);
if (!original.length || JSON.stringify(original)!==JSON.stringify(extracted)) throw Error('original/extracted mismatch');
if (b.getRoot().listAnimations().length || b.getRoot().listNodes().filter(n=>n.getMesh()).length !== original.length) throw Error('unexpected animation or mesh');
console.log(`PASS ${after}: ${original.length} nodes, ${original.reduce((n,x)=>n+x.primitives.length,0)} identical primitives`);
