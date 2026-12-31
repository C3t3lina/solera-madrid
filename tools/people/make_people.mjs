// Trae personas de Microsoft Rocketbox (MIT) y las deja listas para Solera: glb con texturas WebP y siete gestos.
// Uso, desde una carpeta aparte con las dependencias:
//   npm i fbx2gltf @gltf-transform/core @gltf-transform/extensions @gltf-transform/functions sharp
//   node make_people.mjs <carpeta de trabajo> <carpeta de salida> Female_Adult_04 Chef_Female_01 ...
// Después hay que añadir su fila en data/character_models.json y ejecutar tools/bake_characters.gd.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, writeFileSync, readdirSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const need = createRequire(path.join(process.cwd(), 'x.js'));
const { NodeIO } = need('@gltf-transform/core');
const { EXTTextureWebP, ALL_EXTENSIONS } = need('@gltf-transform/extensions');
const { dedup, prune, textureCompress, tangents } = need('@gltf-transform/functions');
const sharp = need('sharp');

const BASE = 'https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/HEAD/Assets/Avatars';
const KEEP = ['AK_03_BrowInnerUp', 'AK_09_EyeBlinkLeft', 'AK_10_EyeBlinkRight', 'AK_25_JawOpen', 'AK_38_MouthPucker', 'AK_44_MouthSmileLeft', 'AK_45_MouthSmileRight'];
const [work, out, ...names] = process.argv.slice(2);
const tool = path.join(process.cwd(), 'node_modules/fbx2gltf/bin', { linux: 'Linux', darwin: 'Darwin', win32: 'Windows_NT' }[process.platform], 'FBX2glTF');

function fetchFile(url, to) {
  if (existsSync(to) && statSync(to).size > 0) return true;
  try { execFileSync('curl', ['-sfL', '--retry', '3', '-o', to, url]); return true; } catch { return false; }
}

for (const name of names) {
  const kind = name.includes('Adult') ? 'Adults' : 'Professions';
  const dir = path.join(work, name);
  mkdirSync(path.join(dir, 'Export'), { recursive: true });
  mkdirSync(path.join(dir, 'Textures'), { recursive: true });
  const fbx = path.join(dir, 'Export', `${name}_facial.fbx`);
  if (!fetchFile(`${BASE}/${kind}/${name}/Export/${name}_facial.fbx`, fbx)) { console.log('sin fbx', name); continue; }
  const raw = path.join(dir, 'raw.glb');
  if (!existsSync(raw)) execFileSync(tool, ['-b', '-i', fbx, '-o', raw, '--long-indices', 'never'], { stdio: 'ignore' });
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
  const doc = await io.read(raw);
  const root = doc.getRoot();
  for (const animation of root.listAnimations()) animation.dispose();
  for (const mesh of root.listMeshes()) {
    // El conversor guarda el nombre de cada gesto en su lista de posiciones.
    const name0 = (target) => target.getAttribute('POSITION')?.getName() ?? '';
    let kept = [];
    for (const prim of mesh.listPrimitives()) {
      for (const target of prim.listTargets()) if (!KEEP.some((k) => name0(target).endsWith(k))) prim.removeTarget(target);
      prim.setAttribute('COLOR_0', null);
      kept = prim.listTargets().map(name0);
    }
    mesh.setWeights(kept.map(() => 0));
    mesh.setExtras({ targetNames: kept });
  }
  for (const node of root.listNodes()) node.setWeights([]);
  // Las texturas se ponen a mano: el nombre del material dice cuál le toca.
  for (const material of root.listMaterials()) {
    const stem = material.getName();
    const add = async (suffix, size) => {
      // Algunas profesiones comparten cuerpo: f110_A_head usa f110_head_color_a.
      const two = stem.match(/^(\w\d+)_([A-Z])_(\w+)$/);
      const file = two ? `${two[1]}_${two[3]}_${suffix}_${two[2].toLowerCase()}` : `${stem}_${suffix}`;
      const tga = path.join(dir, 'Textures', `${file}.tga`);
      if (!fetchFile(`${BASE}/${kind}/${name}/Textures/${file}.tga`, tga)) return null;
      const png = tga.replace('.tga', '.png');
      if (!existsSync(png)) execFileSync('python3', ['-c', 'import sys;from PIL import Image;Image.open(sys.argv[1]).save(sys.argv[2])', tga, png]);
      const image = await sharp(png).resize(size, size, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 86, alphaQuality: 90 }).toBuffer();
      return doc.createTexture(`${stem}_${suffix}`).setImage(image).setMimeType('image/webp');
    };
    const hair = stem.includes('opacity');
    material.setBaseColorTexture(await add('color', 1024)).setBaseColorFactor([1, 1, 1, 1]).setMetallicFactor(0).setRoughnessFactor(1).setMetallicRoughnessTexture(null).setEmissiveTexture(null).setOcclusionTexture(null);
    material.setNormalTexture(hair ? null : await add('normal', 1024));
    material.setAlphaMode(hair ? 'BLEND' : 'OPAQUE');
  }
  doc.createExtension(EXTTextureWebP).setRequired(true);
  await doc.transform(dedup(), prune());
  const id = `rb_${name.toLowerCase()}`;
  await io.write(path.join(out, `${id}.glb`), doc);
  const tris = root.listMeshes().flatMap((m) => m.listPrimitives()).reduce((n, p) => n + p.getIndices().getCount() / 3, 0);
  console.log(id, tris, root.listMaterials().map((m) => m.getName() + (m.getBaseColorTexture() ? '' : ' SIN TEXTURA')).join(' '), root.listMeshes()[0].getExtras().targetNames.length, 'gestos', statSync(path.join(out, `${id}.glb`)).size);
}
