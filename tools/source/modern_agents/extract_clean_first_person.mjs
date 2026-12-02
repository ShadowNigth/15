// Extract original first-person geometry without changing skin or mesh data.
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {prune} from '@gltf-transform/functions';
const [input, output, kind] = process.argv.slice(2);
if (!input || !output || !['glove','agent'].includes(kind)) throw Error('input output glove|agent required');
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(input);
for (const animation of doc.getRoot().listAnimations()) animation.dispose();
let kept = 0;
for (const node of doc.getRoot().listNodes()) {
 if (!node.getMesh()) continue;
 const name = node.getName();
 const keep = kind === 'glove' ? name.endsWith('.viewmodel') : name.startsWith('agent_hands_firstperson_') || name.startsWith('agent_sleeves_firstperson_');
 if (keep) kept++; else node.dispose();
}
if (kept !== (kind === 'glove' ? 1 : 2)) throw Error(`unexpected first-person mesh count ${kept}`);
await doc.transform(prune({keepAttributes:true}));
await io.write(output, doc);
console.log(`Extracted ${output}: ${kept} source nodes`);
