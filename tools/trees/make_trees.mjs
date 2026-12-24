// Genera los árboles de assets/models/trees con EZ-Tree (MIT, Daniel Greenheck).
// Uso: npm i three esbuild @dgreenheck/ez-tree && node make_trees.mjs <carpeta de salida>
// Cada especie sale en dos versiones: cerca (_n) y lejos (_f). Medidas en metros.
import { build } from 'esbuild';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const out = process.argv[2] ?? '../../assets/models/trees';
const lib = path.resolve('node_modules/@dgreenheck/ez-tree');
fs.mkdirSync(out, { recursive: true });
// Fuera del navegador no hay texturas que cargar: solo interesa la geometría.
await build({
  stdin: { contents: `export * as THREE from 'three'; export { Tree } from '${lib}/src/lib/tree.js';`, resolveDir: process.cwd() },
  bundle: true, format: 'esm', platform: 'node', outfile: '.bundle.mjs', logLevel: 'error',
  plugins: [{ name: 'sin-texturas', setup(b) {
    b.onResolve({ filter: /textures$/ }, () => ({ path: 'textures', namespace: 'stub' }));
    b.onLoad({ filter: /.*/, namespace: 'stub' }, () => ({ contents: 'export const getBarkTexture=()=>null; export const getLeafTexture=()=>null;' }));
  } }],
});
const { THREE, Tree } = await import(pathToFileURL(path.resolve('.bundle.mjs')).href);

const SPECIES = {
  platano: { seeds: [11, 47, 83], len: [4.6, 2.7, 1.45, 0.75], rad: [0.19, 0.6, 0.6, 0.6], kids: [9, 5, 4], angle: [0, 52, 48, 45], start: [0, 0.52, 0.25, 0.1], gnarl: [0.03, 0.12, 0.16, 0.1], up: 0.008, leaves: 7, size: 0.62, height: 8.2 },
  olivo: { seeds: [5, 29], len: [1.5, 1.5, 1.0, 0.6], rad: [0.24, 0.62, 0.6, 0.6], kids: [7, 5, 4], angle: [0, 58, 55, 50], start: [0, 0.5, 0.2, 0.1], gnarl: [0.16, 0.28, 0.26, 0.15], up: 0.01, leaves: 7, size: 0.42, height: 3.9 },
  encina: { seeds: [17, 61], len: [2.2, 2.7, 1.5, 0.8], rad: [0.3, 0.62, 0.6, 0.6], kids: [8, 6, 4], angle: [0, 62, 52, 48], start: [0, 0.6, 0.2, 0.1], gnarl: [0.1, 0.2, 0.22, 0.12], up: 0.004, leaves: 7, size: 0.6, height: 5.6 },
};

function make(s, seed) {
  const tree = new Tree();
  const o = tree.options;
  o.seed = seed;
  o.branch.levels = 3;
  const seg = [10, 6, 4, 3];
  const sec = [9, 6, 4, 2];
  for (let i = 0; i < 4; i++) {
    o.branch.length[i] = s.len[i]; o.branch.radius[i] = s.rad[i]; o.branch.sections[i] = sec[i]; o.branch.segments[i] = seg[i];
    o.branch.taper[i] = 0.72; o.branch.gnarliness[i] = s.gnarl[i]; o.branch.twist[i] = 0;
    if (i > 0) { o.branch.angle[i] = s.angle[i]; o.branch.start[i] = s.start[i]; }
    if (i < 3) o.branch.children[i] = s.kids[i];
  }
  o.branch.force.strength = s.up;
  o.leaves.count = s.leaves;
  o.leaves.start = 0; o.leaves.angle = 48; o.leaves.sizeVariance = 0.35;
  o.leaves.size = s.size; o.leaves.billboard = 'double';
  tree.generate();
  return tree;
}

function data(mesh, scale) {
  const g = mesh.geometry, p = Float32Array.from(g.attributes.position.array, (v) => v * scale);
  return { pos: p, nor: Float32Array.from(g.attributes.normal.array), uv: Float32Array.from(g.attributes.uv.array), idx: Uint32Array.from(g.index.array) };
}

// De lejos: el mismo árbol con el tronco, las ramas gordas y una de cada siete hojas, más grande.
function thin(bark, leaf, limbs) {
  const keep = [], grow = 2.35;
  for (let q = 0; q * 12 < leaf.pos.length; q += 7) keep.push(q);
  const pick = (a, n) => { const o = new a.constructor(keep.length * n * 4); keep.forEach((q, i) => o.set(a.subarray(q * n * 4, (q + 1) * n * 4), i * n * 4)); return o; };
  const f = { pos: pick(leaf.pos, 3), nor: pick(leaf.nor, 3), uv: pick(leaf.uv, 2) };
  keep.forEach((_, i) => { for (let a = 0; a < 3; a++) { let c = 0; for (let v = 0; v < 4; v++) c += f.pos[i * 12 + v * 3 + a] / 4; for (let v = 0; v < 4; v++) f.pos[i * 12 + v * 3 + a] = c + (f.pos[i * 12 + v * 3 + a] - c) * grow; } });
  f.idx = Uint32Array.from(keep.flatMap((_, i) => [0, 1, 2, 0, 2, 3].map((v) => v + i * 4)));
  const idx = bark.idx.slice(0, limbs * 3), last = Math.max(...idx) + 1;
  return [{ pos: bark.pos.slice(0, last * 3), nor: bark.nor.slice(0, last * 3), uv: bark.uv.slice(0, last * 2), idx }, f];
}

// Normales de copa: la luz resbala por todo el volumen, no hoja a hoja. El color guarda la sombra interior y el vaivén.
function crown(leaf) {
  const min = [1e9, 1e9, 1e9], max = [-1e9, -1e9, -1e9];
  for (let i = 0; i < leaf.pos.length; i++) { const k = i % 3; min[k] = Math.min(min[k], leaf.pos[i]); max[k] = Math.max(max[k], leaf.pos[i]); }
  const c = min.map((v, k) => (v + max[k]) / 2), r = min.map((v, k) => Math.max(0.1, (max[k] - v) / 2));
  leaf.col = new Uint8Array((leaf.pos.length / 3) * 4);
  for (let i = 0; i < leaf.pos.length / 3; i++) {
    const v = [0, 1, 2].map((k) => (leaf.pos[i * 3 + k] - c[k]) / r[k]);
    v[1] += 0.25;
    const l = Math.hypot(...v) || 1;
    const n = [0, 1, 2].map((k) => (v[k] / l) * 0.8 + leaf.nor[i * 3 + k] * 0.35);
    const m = Math.hypot(...n) || 1;
    n.forEach((x, k) => { leaf.nor[i * 3 + k] = x / m; });
    const deep = Math.min(1, l), low = Math.min(1, Math.max(0, (v[1] + 1) / 2));
    leaf.col.set([Math.round(255 * (0.4 + 0.6 * deep * deep) * (0.72 + 0.28 * low)), Math.round(255 * Math.min(1, deep)), 0, 255], i * 4);
  }
  return leaf;
}

function glb(parts) {
  const chunks = [], views = [], acc = [], prims = [];
  let at = 0;
  const add = (arr, target) => { const b = Buffer.from(arr.buffer, arr.byteOffset, arr.byteLength); const pad = (4 - (b.length % 4)) % 4; views.push({ buffer: 0, byteOffset: at, byteLength: b.length, target }); chunks.push(b, Buffer.alloc(pad)); at += b.length + pad; return views.length - 1; };
  parts.forEach((d, i) => {
    const n = d.pos.length / 3, min = [1e9, 1e9, 1e9], max = [-1e9, -1e9, -1e9];
    for (let k = 0; k < d.pos.length; k++) { min[k % 3] = Math.min(min[k % 3], d.pos[k]); max[k % 3] = Math.max(max[k % 3], d.pos[k]); }
    const at_ = {};
    acc.push({ bufferView: add(d.pos, 34962), componentType: 5126, count: n, type: 'VEC3', min, max }); at_.POSITION = acc.length - 1;
    acc.push({ bufferView: add(d.nor, 34962), componentType: 5126, count: n, type: 'VEC3' }); at_.NORMAL = acc.length - 1;
    acc.push({ bufferView: add(d.uv, 34962), componentType: 5126, count: n, type: 'VEC2' }); at_.TEXCOORD_0 = acc.length - 1;
    if (d.col) { acc.push({ bufferView: add(d.col, 34962), componentType: 5121, normalized: true, count: n, type: 'VEC4' }); at_.COLOR_0 = acc.length - 1; }
    acc.push({ bufferView: add(d.idx, 34963), componentType: 5125, count: d.idx.length, type: 'SCALAR' });
    prims.push({ attributes: at_, indices: acc.length - 1, material: i });
  });
  const json = Buffer.from(JSON.stringify({ asset: { version: '2.0', generator: 'SOLERA make_trees (EZ-Tree)' }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ name: 'Tree', mesh: 0 }], meshes: [{ primitives: prims }], materials: [{ name: 'bark' }, { name: 'leaf', doubleSided: true }], accessors: acc, bufferViews: views, buffers: [{ byteLength: at }] }));
  const jp = Buffer.concat([json, Buffer.alloc((4 - (json.length % 4)) % 4, 0x20)]), bin = Buffer.concat(chunks);
  const h = Buffer.alloc(12); h.writeUInt32LE(0x46546c67, 0); h.writeUInt32LE(2, 4); h.writeUInt32LE(28 + jp.length + bin.length, 8);
  const c1 = Buffer.alloc(8); c1.writeUInt32LE(jp.length, 0); c1.writeUInt32LE(0x4e4f534a, 4);
  const c2 = Buffer.alloc(8); c2.writeUInt32LE(bin.length, 0); c2.writeUInt32LE(0x004e4942, 4);
  return Buffer.concat([h, c1, jp, c2, bin]);
}

for (const [name, s] of Object.entries(SPECIES)) s.seeds.forEach((seed, i) => {
  const t = make(s, seed);
  const box = new THREE.Box3().setFromBufferAttribute(t.leavesMesh.geometry.attributes.position);
  const k = s.height / box.max.y;
  const bark = data(t.branchesMesh, k), raw = data(t.leavesMesh, k);
  const [limbs, few] = thin(bark, raw, 180 + s.kids[0] * 72);
  for (const [tag, b, l] of [['n', bark, raw], ['f', limbs, few]]) {
    fs.writeFileSync(path.join(out, `${name}_${i + 1}_${tag}.glb`), glb([b, crown(l)]));
    console.log(name, i + 1, tag, 'tronco', b.idx.length / 3, 'hojas', l.idx.length / 3, 'ancho', ((box.max.x - box.min.x) * k).toFixed(1), 'copa desde', (box.min.y * k).toFixed(1));
  }
});
fs.rmSync('.bundle.mjs');
