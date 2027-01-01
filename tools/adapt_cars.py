#!/usr/bin/env python3
"""Adapta coches CC0 de una sola malla (Mint, https://mint.gg/free-3d-models) a Solera.
Separa las ruedas, encaja los ejes en los del juego y saca una máscara de pintura, cristal y luces.
Uso: python3 -I tools/adapt_cars.py <carpeta con los .glb> <carpeta de salida>
"""
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

FRONT, REAR, RADIUS = -1.38, 1.28, 0.34  # Ejes y rueda de scripts/vehicles/car.gd.
SIZE = 1024
# Cajas de las luces en medidas del original (1,9 de largo, suelo en 0): z mínima, y desde, y hasta, |x| mínima.
CARS = {
    "compacto": dict(src="Cream-Hatchback-Car", width=1.78, lamp=(0.70, 0.262, 0.365, 0.225), tail=(0.68, 0.36, 0.47, 0.2)),
    "utilitario": dict(src="1990s-Compact-Hatchback", width=1.66, lamp=(0.76, 0.325, 0.425, 0.2), tail=(0.79, 0.34, 0.54, 0.3)),
    "berlina": dict(src="Burgundy-Sedan-Car", width=1.84, lamp=(0.70, 0.25, 0.335, 0.2), tail=(0.68, 0.32, 0.42, 0.1)),
    "familiar": dict(src="1990s-Family-Sedan", width=1.74, lamp=(0.72, 0.235, 0.32, 0.1), tail=(0.78, 0.30, 0.44, 0.18)),
    "todocamino": dict(src="Blue-Crossover-SUV", width=1.86, lamp=(0.72, 0.37, 0.455, 0.15), tail=(0.64, 0.40, 0.55, 0.12)),
    "clasico": dict(src="1980s-Boxy-Sedan", width=1.68, lamp=(0.86, 0.215, 0.29, 0.18), tail=(0.86, 0.21, 0.31, 0.16)),
    "furgoneta": dict(src="Compact-Cargo-Van", width=1.84, lamp=(0.74, 0.39, 0.54, 0.24), tail=(0.79, 0.40, 0.72, 0.3)),
    "cupe": dict(src="Burgundy-Coupe-Car", width=1.84, lamp=(0.72, 0.245, 0.30, 0.16), tail=(0.80, 0.325, 0.41, 0.1)),
    "camioneta": dict(src="Compact-Pickup-Truck", width=1.62, lamp=(0.87, 0.345, 0.435, 0.2), tail=(0.86, 0.33, 0.40, 0.24), door=0.44),
}


def load(path):
    data = path.read_bytes()
    n = struct.unpack("<I", data[12:16])[0]
    doc, blob = json.loads(data[20 : 20 + n]), data[28 + n :]

    def view(i):
        v = doc["bufferViews"][i]
        return blob[v.get("byteOffset", 0) :][: v["byteLength"]]

    def read(i):
        a = doc["accessors"][i]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        out = np.frombuffer(view(a["bufferView"])[a.get("byteOffset", 0) :], kind, a["count"] * wide)
        return out.reshape(-1, wide) if wide > 1 else out

    def image(slot):
        return Image.open(io.BytesIO(view(doc["images"][doc["textures"][slot["index"]]["source"]]["bufferView"]))).convert("RGB")

    prim, mat = doc["meshes"][0]["primitives"][0], doc["materials"][0]
    at = prim["attributes"]
    return dict(
        pos=read(at["POSITION"]).astype(float), nrm=read(at["NORMAL"]).astype(float), uv=read(at["TEXCOORD_0"]).astype(float),
        tri=read(prim["indices"]).astype(int).reshape(-1, 3),
        color=image(mat["pbrMetallicRoughness"]["baseColorTexture"]), mr=image(mat["pbrMetallicRoughness"]["metallicRoughnessTexture"]), normal=image(mat["normalTexture"]),
    )


def axles(car):
    """Centro y radio de las ruedas: bajo el faldón solo asoman ellas. Círculo ajustado a su contorno inferior."""
    rng = np.random.default_rng(1)
    t = car["pos"][car["tri"]]
    t = t[t[:, :, 1].min(1) < 0.06]
    area = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    k = rng.choice(len(t), 400000, p=area / area.sum())
    w = rng.random((len(k), 2))
    w[w.sum(1) > 1] = 1 - w[w.sum(1) > 1]
    p = t[k, 0] * (1 - w.sum(1))[:, None] + t[k, 1] * w[:, :1] + t[k, 2] * w[:, 1:]
    low = p[p[:, 1] < 0.05]
    out = []
    for side in (1, -1):
        q = low[low[:, 2] * side > 0]
        rows = []
        for h in np.arange(0.006, 0.05, 0.002):
            band = q[np.abs(q[:, 1] - h) < 0.001][:, 2]
            if len(band) > 20:
                rows += [(np.percentile(band, 0.5), h), (np.percentile(band, 99.5), h)]
        z, y = np.array(rows).T
        # z² + y² = 2·z0·z + 2·r·y + c, con el suelo en y = 0.
        m = np.stack([2 * z, 2 * y, np.ones_like(z)], 1)
        z0, y0, c = np.linalg.lstsq(m, z**2 + y**2, rcond=None)[0]
        out.append((z0, (y0 + np.sqrt(c + z0**2 + y0**2)) / 2))
    x = np.abs(low[:, 0])
    return out, np.percentile(x, 2), np.percentile(x, 99.5)


def lab(rgb):
    c = rgb / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    f = np.cbrt(np.clip(c @ m.T / np.array([0.9505, 1.0, 1.089]), 1e-4, None))
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def bake(car):
    """Posición y normal de cada punto de la textura."""
    where, facing = np.full((SIZE, SIZE, 3), np.nan), np.zeros((SIZE, SIZE, 3))
    uv = (car["uv"] % 1.0) * SIZE
    for tri in car["tri"]:
        a, b, c = uv[tri]
        lo, hi = np.floor(np.min([a, b, c], 0)).astype(int) - 1, np.ceil(np.max([a, b, c], 0)).astype(int) + 1
        if (hi - lo).max() > SIZE / 2:
            continue
        x, y = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], SIZE)), np.arange(max(lo[1], 0), min(hi[1], SIZE)))
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9 or x.size == 0:
            continue
        u = ((b[1] - c[1]) * (x + 0.5 - c[0]) + (c[0] - b[0]) * (y + 0.5 - c[1])) / d
        v = ((c[1] - a[1]) * (x + 0.5 - c[0]) + (a[0] - c[0]) * (y + 0.5 - c[1])) / d
        ok = (u > -0.15) & (v > -0.15) & (u + v < 1.15)
        w = np.stack([u[ok], v[ok], 1 - u[ok] - v[ok]], 1)
        where[y[ok], x[ok]] = w @ car["pos"][tri]
        facing[y[ok], x[ok]] = w @ car["nrm"][tri]
    return where, facing


def name_has_plain_lights(spec):
    """Coches cuyo piloto trasero no viene dibujado en rojo: se pone la caja entera."""
    return spec["src"] in ("1980s-Boxy-Sedan", "Compact-Pickup-Truck")


def masks(car, spec):
    where, facing = bake(car)
    known = ~np.isnan(where[..., 0])
    p = np.nan_to_num(where)
    rgb = np.asarray(car["color"].resize((SIZE, SIZE), Image.LANCZOS), float)
    tone = lab(rgb)
    # La pintura es el color de las puertas: entre ruedas, mirando al lado y por debajo de las lunas.
    door = known & (np.abs(facing[..., 0]) > 0.8) & (p[..., 1] > spec.get("door", 0.17)) & (p[..., 1] < spec.get("door", 0.17) + 0.15) & (np.abs(p[..., 2]) < 0.34) & (tone[..., 0] > 9)
    main = np.median(tone[door], 0)
    force = np.hypot(tone[..., 1], tone[..., 2])
    strong = np.hypot(main[1], main[2]) > 12
    if strong:
        # Con color propio manda el tono: el brillo dibujado aclara la chapa, pero no le cambia el matiz.
        turn = np.abs(np.angle(np.exp(1j * (np.arctan2(tone[..., 2], tone[..., 1]) - np.arctan2(main[2], main[1])))))
        paint = np.clip((1.0 - turn) / 0.35, 0, 1) * np.clip((force - 0.12 * np.hypot(main[1], main[2])) / (0.2 * np.hypot(main[1], main[2])), 0, 1)
    else:
        away = np.hypot(tone[..., 1] - main[1], tone[..., 2] - main[2])
        paint = np.clip(1.5 - away / 13.0, 0, 1) * np.clip((tone[..., 0] - (main[0] - 34)) / 12, 0, 1)
    paint = paint * (p[..., 1] > 0.065)
    ahead, high, aside = p[..., 2], p[..., 1], np.abs(p[..., 0])

    def box(b, sign):
        return known & (ahead * sign > b[0]) & (high > b[1]) & (high < b[2]) & (aside > b[3])

    front, back = box(spec["lamp"], 1), box(spec["tail"], -1)
    lamp = front * np.clip(1 - paint * 1.4, 0, 1)
    red = np.clip((rgb[..., 0] - 1.15 * np.maximum(rgb[..., 1], rgb[..., 2]) - 5) / 22, 0, 1)
    tail = back * (red if spec["src"] != "1990s-Compact-Hatchback" else 1.0) * (np.abs(facing[..., 1]) < 0.75)
    if name_has_plain_lights(spec):
        tail = back * 1.0
    paint = paint * (1 - lamp) * (1 - tail)
    belt = np.percentile(high[known], 99) * 0.5
    body = np.hypot(main[1], main[2])
    # Una luna es oscura y casi sin color, aunque le caiga algún reflejo de la chapa.
    dim = (force < (max(14.0, body * 0.62) if strong else 16.0)) & (tone[..., 0] < max(58.0, main[0] - 13)) & ((facing[..., 1] < 0.86) | (facing[..., 1] < 0.95) & (high < np.percentile(high[known], 99.5) * 0.93))
    glass = (known & (high > belt) & dim) * (1 - tail) * (1 - lamp)
    if spec["src"] == "1990s-Family-Sedan":
        # Sus lunas son claras: lo que no es pintura por encima de la cintura.
        glass = np.maximum(glass * (force < body * 0.45), (known & (high > belt)) * (1 - np.clip(paint * 1.6, 0, 1)))
    solid = Image.fromarray((np.clip(glass, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(7))
    glass = np.asarray(solid, float) / 255
    paint = paint * (1 - glass)
    out = np.stack([paint, glass, lamp, tail], -1)
    light = main[0]
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA"), known, main, light


def liner(z, r, inner, outer, k=20):
    """Forro negro del paso de rueda: sin él se vería el coche hueco."""
    pos, nrm, tri = [], [], []
    for side in (-1, 1):
        base = len(pos)
        for i in range(k + 1):
            a = np.pi * (i / k * 1.24 - 0.12)
            for x in (inner, outer):
                pos.append((side * x, RADIUS + np.sin(a) * r, z + np.cos(a) * r))
                nrm.append((0, -np.sin(a), -np.cos(a)))
        for i in range(k):
            a, b, c, d = base + i * 2, base + i * 2 + 1, base + i * 2 + 2, base + i * 2 + 3
            tri += [(a, b, c), (b, d, c), (a, c, b), (b, c, d)]
        hub = len(pos)
        pos.append((side * inner, RADIUS, z)); nrm.append((side, 0, 0))
        for i in range(k + 1):
            a = np.pi * (i / k * 1.24 - 0.12)
            pos.append((side * inner, RADIUS + np.sin(a) * r, z + np.cos(a) * r)); nrm.append((side, 0, 0))
        for i in range(k):
            tri += [(hub, hub + 1 + i, hub + 2 + i), (hub, hub + 2 + i, hub + 1 + i)]
    return pos, nrm, tri


def write(path, parts):
    """parts: [(material, pos, nrm, uv, tri)]"""
    blob, views, acc, prims = b"", [], [], []

    def push(a, kind, comp, target, bounds=False):
        nonlocal blob
        raw = a.tobytes()
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(raw), target=target))
        blob += raw + b"\0" * (-len(raw) % 4)
        item = dict(bufferView=len(views) - 1, componentType=comp, count=len(a) if kind != "SCALAR" else a.size, type=kind)
        if bounds:
            item.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(item)
        return len(acc) - 1

    for i, (_, pos, nrm, uv, tri) in enumerate(parts):
        at = dict(POSITION=push(np.asarray(pos, "<f4"), "VEC3", 5126, 34962, True), NORMAL=push(np.asarray(nrm, "<f4"), "VEC3", 5126, 34962), TEXCOORD_0=push(np.asarray(uv, "<f4"), "VEC2", 5126, 34962))
        prims.append(dict(attributes=at, indices=push(np.asarray(tri, "<u4").ravel(), "SCALAR", 5125, 34963), material=i))
    doc = dict(asset=dict(version="2.0", generator="solera adapt_cars"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=path.stem)], meshes=[dict(primitives=prims, name=path.stem)],
        materials=[dict(name=p[0]) for p in parts], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))])
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)


def pick(car, tris):
    used, back = np.unique(tris, return_inverse=True)
    return car["pos"][used], car["nrm"][used], car["uv"][used], back.reshape(-1, 3)


def adapt(name, spec, source, target):
    car = load(source / f"mint-originals-{spec['src']}.glb")
    car["pos"][:, 1] -= car["pos"][:, 1].min()
    ((zf, rf), (zr, rr)), xin, xout = axles(car)
    r = (rf + rr) / 2
    mask, known, main, light = masks(car, spec)
    mid = car["pos"][car["tri"]].mean(1)
    near = car["pos"][car["tri"]]
    wheel = np.zeros(len(mid), bool)
    first = None
    for z in (zf, zr):
        gap = np.hypot(near[:, :, 2] - z, near[:, :, 1] - r).max(1)
        one = (gap < r * 1.035) & (np.abs(mid[:, 0]) > xin - 0.05)
        wheel |= one
        if z == zf:
            first = one & (mid[:, 0] < 0)  # Al girar el coche media vuelta, el lado izquierdo pasa a ser el derecho.
    body_x = np.abs(car["pos"][(car["pos"][:, 1] > 0.2) & (car["pos"][:, 1] < 0.3)][:, 0]).max()
    sx, sz = spec["width"] / 2 / body_x, (REAR - FRONT) / (zf - zr)
    sy = np.clip(RADIUS / r, sz * 0.95, sz * 1.04)
    drop = RADIUS - r * sy  # El buje del dibujo, a la altura del buje de la física.
    turn = np.array([-sx, sy, -sz])
    shift = np.array([0, drop, FRONT + zf * sz])

    def place(p, n):
        q = n / turn
        return p * turn + shift, q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)

    pos, nrm, uv, tri = pick(car, car["tri"][~wheel])
    pos, nrm = place(pos, nrm)
    dark = ([], [], [])
    for z in (FRONT, REAR):
        a, b, c = liner(z, max(RADIUS, r * sy) * 1.13, xin * sx - 0.1, xout * sx - 0.03)
        base = len(dark[0])
        dark[0].extend(a); dark[1].extend(b); dark[2].extend([tuple(i + base for i in t) for t in c])
    write(target / f"{name}.glb", [("body", pos, nrm, uv, tri), ("black", dark[0], dark[1], np.zeros((len(dark[0]), 2)), dark[2])])
    wp, wn, wu, wt = pick(car, car["tri"][first])
    wp, wn = place(wp, wn)
    wp -= np.array([0.72, RADIUS, FRONT])
    wp[:, 1] *= RADIUS / (r * sy)
    wp[:, 2] *= RADIUS / (r * sz)
    # Tapa trasera de goma.
    k = 24
    back = wp[:, 0].min() + 0.02
    cap = [(back, 0, 0)] + [(back, np.cos(i * 2 * np.pi / k) * RADIUS * 0.96, np.sin(i * 2 * np.pi / k) * RADIUS * 0.96) for i in range(k)]
    ct = [(0, 1 + i, 1 + (i + 1) % k) for i in range(k)] + [(0, 1 + (i + 1) % k, 1 + i) for i in range(k)]
    write(target / f"{name}_rueda.glb", [("tyre", wp, wn, wu, wt), ("rubber", cap, [(-1, 0, 0)] * (k + 1), np.zeros((k + 1, 2)), ct)])
    car["color"].resize((SIZE, SIZE), Image.LANCZOS).save(target / f"{name}_color.webp", quality=92)
    car["normal"].resize((SIZE, SIZE), Image.LANCZOS).save(target / f"{name}_normal.webp", quality=92)
    car["mr"].resize((SIZE, SIZE), Image.LANCZOS).save(target / f"{name}_orm.webp", quality=90)
    mask.filter(ImageFilter.GaussianBlur(0.6)).save(target / f"{name}_mask.png", optimize=True)
    size = pos.max(0) - pos.min(0)
    print(f"{name:11s} ejes {zf:.3f} {zr:.3f} radio {r:.3f} escala {sx:.2f} {sy:.2f} {sz:.2f} mide {size.round(2)} rueda {len(wt)} cuerpo {len(tri)} pintura {main.round()} luz {light:.0f}")
    return {"light": round(float(np.clip(((light + 16) / 116) ** 3, 0.01, 1)), 4), "rear": round(float(pos[:, 2].max()), 3), "front": round(float(pos[:, 2].min()), 3), "roof": round(float(np.percentile(pos[np.abs(pos[:, 0]) < 0.3][:, 1], 99)), 3)}


if __name__ == "__main__":
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    facts = {name: adapt(name, spec, source, target) for name, spec in CARS.items()}
    (target / "coches.json").write_text(json.dumps(facts, indent=1) + "\n")
