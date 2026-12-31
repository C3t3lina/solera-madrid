#!/usr/bin/env python3
"""Genera los vehículos propios de Solera: malla .glb y dos máscaras .png por modelo.

Diseño original, sin marcas ni planos de coches reales. Uso: python3 tools/make_vehicles.py assets/models/vehicles [solo estos modelos]
Necesita numpy y Pillow. La pintura, el cristal y las luces los pone shaders/vehicle.gdshader a partir de las máscaras:
  *_a.png  R cristal, G plástico negro, B juntas de chapa
  *_b.png  R faro, G piloto, B cromado
"""
import json, struct, sys
import numpy as np
from PIL import Image, ImageDraw

S = 2048
TILES = {  # x, y, ancho, alto
    "side": (4, 4, 2040, 500), "cabin": (4, 512, 1390, 400), "wind": (1402, 512, 642, 400),
    "top": (4, 920, 2040, 560), "front": (4, 1488, 760, 552), "rear": (772, 1488, 760, 552),
    "back": (1540, 1488, 504, 270), "roof": (1540, 1766, 504, 270),
}


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spaced(lo, hi, r, n, k=5):
    """Cortes de la rejilla: apretados en las esquinas redondeadas."""
    a = lo + r * (1 - np.cos(np.linspace(0, np.pi / 2, k + 1)))
    b = hi - r * (1 - np.cos(np.linspace(np.pi / 2, 0, k + 1)))
    return np.concatenate([a, np.linspace(lo + r, hi - r, n + 2)[1:-1], b])


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, mat, p, n, uv, idx):
        q = self.parts.setdefault(mat, [[], [], [], [], 0])
        q[0].append(p); q[1].append(n); q[2].append(uv); q[3].append(idx + q[4]); q[4] += len(p)

    def box(self, lo, hi, r, cuts, bend, tiles, mat="body", skip=()):
        """Caja redondeada, deformada por bend(). Las normales se promedian en las aristas."""
        k = 4 if tiles else 1
        lo, hi = np.array(lo, float), np.array(hi, float)
        ax = [spaced(lo[i], hi[i], r[i] if hasattr(r, "__len__") else r, cuts[i], k) for i in range(3)]
        rr = np.array(r if hasattr(r, "__len__") else [r] * 3, float)
        P, T, I, base = [], [], [], 0
        faces = [("right", 0, 1, 2, 1), ("left", 0, 0, 2, 1), ("up", 1, 1, 0, 2), ("down", 1, 0, 0, 2), ("back", 2, 1, 0, 1), ("front", 2, 0, 0, 1)]
        for name, axis, side, a, b in faces:
            if name in skip:
                continue
            A, B = np.meshgrid(ax[a], ax[b], indexing="ij")
            p = np.zeros(A.shape + (3,))
            p[..., a], p[..., b] = A, B
            p[..., axis] = hi[axis] if side else lo[axis]
            na, nb = A.shape
            u, v = (A - lo[a]) / (hi[a] - lo[a]), (B - lo[b]) / (hi[b] - lo[b])
            tile = tiles.get(name)
            if tile:
                x, y, w, h = TILES[tile]
                if tile in ("top", "roof"):  # a lo largo del coche en horizontal
                    uv = np.stack([x + v * w, y + u * h], -1) / S
                else:
                    uv = np.stack([x + u * w, y + (1 - v) * h], -1) / S
            else:
                uv = np.zeros(A.shape + (2,)) + 0.9995
            P.append(p.reshape(-1, 3)); T.append(uv.reshape(-1, 2))
            i, j = np.meshgrid(np.arange(na - 1), np.arange(nb - 1), indexing="ij")
            q = (i * nb + j).ravel()
            tri = np.stack([q, q + nb, q + nb + 1, q, q + nb + 1, q + 1], -1).reshape(-1, 3)
            I.append((tri + base, axis, side)); base += na * nb
        P, T = np.concatenate(P), np.concatenate(T)
        key = np.round(P, 5)
        inner = np.clip(P, lo + rr, hi - rr)
        d = (P - inner) / rr
        ln = np.linalg.norm(d, axis=1, keepdims=True)
        out = np.where(ln > 1e-6, inner + d / np.maximum(ln, 1e-6) * rr, P)
        out = bend(out)
        idx = np.concatenate([t for t, _, _ in I])
        _, weld = np.unique(key, axis=0, return_inverse=True)
        weld = weld.ravel()
        f = np.cross(out[idx[:, 1]] - out[idx[:, 0]], out[idx[:, 2]] - out[idx[:, 0]])
        mid = out[idx].mean(1) - np.array([0, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2])
        # Orientación: cada cara mira hacia fuera.
        want = np.concatenate([np.tile(np.eye(3)[k] * (1 if s else -1), (len(t), 1)) for t, k, s in I])
        flip = (f * want).sum(1) < 0
        idx[flip] = idx[flip][:, [0, 2, 1]]; f[flip] *= -1
        nn = np.zeros((weld.max() + 1, 3))
        for c in range(3):
            np.add.at(nn, weld[idx[:, c]], f)
        n = nn[weld]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        self.add(mat, out, n, T, idx)

    def lathe(self, mat, profile, seg=36, center=(0, 0, 0), arc=np.pi):
        """Revolución alrededor del eje X. profile: [(x, radio)]."""
        pr = np.array(profile, float)
        for a, b in zip(pr[:-1], pr[1:]):
            t = np.linspace(-arc, arc, seg + 1)
            c, s = np.cos(t), np.sin(t)
            p = np.concatenate([np.stack([np.full_like(t, a[0]), a[1] * c, a[1] * s], -1), np.stack([np.full_like(t, b[0]), b[1] * c, b[1] * s], -1)])
            d = b - a
            nx, nr = -d[1], d[0]
            l = np.hypot(nx, nr)
            n = np.stack([np.full_like(t, nx / l), nr / l * c, nr / l * s], -1)
            n = np.concatenate([n, n])
            i = np.arange(seg)
            k = seg + 1
            idx = np.stack([i, i + 1, i + k, i + 1, i + k + 1, i + k], -1).reshape(-1, 3)
            f = np.cross(p[idx[:, 1]] - p[idx[:, 0]], p[idx[:, 2]] - p[idx[:, 0]])
            bad = (f * n[idx[:, 0]]).sum(1) < 0
            idx[bad] = idx[bad][:, [0, 2, 1]]
            self.add(mat, p + np.array(center), n, np.zeros((len(p), 2)) + 0.9995, idx)

    def write(self, path):
        blob, views, acc, prims, mats = b"", [], [], [], []

        def put(a, target, typ, comp):
            nonlocal blob
            blob += b"\0" * (-len(blob) % 4)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            e = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a) if typ != "SCALAR" else a.size, "type": typ}
            if typ == "VEC3":
                e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
            acc.append(e); blob += a.tobytes()
            return len(acc) - 1
        for name, (p, n, u, i, _) in self.parts.items():
            p, n, u, i = (np.concatenate(x) for x in (p, n, u, i))
            prims.append({"attributes": {"POSITION": put(p.astype("<f4"), 34962, "VEC3", 5126), "NORMAL": put(n.astype("<f4"), 34962, "VEC3", 5126),
                                         "TEXCOORD_0": put(u.astype("<f4"), 34962, "VEC2", 5126)}, "indices": put(i.astype("<u4").ravel(), 34963, "SCALAR", 5125), "material": len(mats)})
            mats.append({"name": name, "pbrMetallicRoughness": {}})
        doc = {"asset": {"version": "2.0", "generator": "Solera make_vehicles.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "Body", "mesh": 0}],
               "meshes": [{"name": "Body", "primitives": prims}], "materials": mats, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
        j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); blob += b"\0" * (-len(blob) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + blob)
        return sum(len(np.concatenate(q[3])) for q in self.parts.values())


class Art:
    """Dibuja en las seis máscaras con coordenadas de 0 a 1 dentro de cada pieza."""
    K = 2

    def __init__(self):
        self.im = {c: Image.new("L", (S * self.K, S * self.K), 0) for c in ("glass", "trim", "seam", "head", "tail", "chrome")}
        self.dr = {c: ImageDraw.Draw(i) for c, i in self.im.items()}

    def pt(self, tile, u, v):
        x, y, w, h = TILES[tile]
        return ((x + u * w) * self.K, (y + (1 - v) * h) * self.K)

    def poly(self, ch, tile, pts, v=255, round_px=0):
        q = [self.pt(tile, *p) for p in pts]
        if round_px:
            q = smooth(q, round_px * self.K)
        self.dr[ch].polygon(q, fill=v)

    def line(self, ch, tile, pts, w=3, v=255, round_px=0):
        q = [self.pt(tile, *p) for p in pts]
        if round_px:
            q = smooth(q, round_px * self.K, closed=pts[0] == pts[-1])
        self.dr[ch].line(q, fill=v, width=int(w * self.K), joint="curve")

    def save(self, stem):
        im = {c: i.resize((S, S), Image.LANCZOS) for c, i in self.im.items()}
        Image.merge("RGB", [im["glass"], im["trim"], im["seam"]]).save(stem + "_a.png")
        Image.merge("RGB", [im["head"], im["tail"], im["chrome"]]).save(stem + "_b.png")


def smooth(q, r, closed=True):
    """Redondea las esquinas de un polígono."""
    if q[0] == q[-1]:
        q = q[:-1]
    out, n = [], len(q)
    for i in range(n):
        b = np.array(q[i])
        if not closed and i in (0, n - 1):
            out.append(tuple(b)); continue
        a, c = np.array(q[i - 1]), np.array(q[(i + 1) % n])
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        k = min(r, la * 0.48, lc * 0.48)
        p, s = b + (a - b) / la * k, b + (c - b) / lc * k
        for t in np.linspace(0, 1, 9):
            out.append(tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * s))
    return out + ([out[0]] if closed else [])


def curve(points):
    x, y = np.array(points, float).T
    fine = np.linspace(x[0], x[-1], 400)
    v = np.interp(fine, x, y)
    k = np.hanning(41); k /= k.sum()
    v = np.convolve(np.pad(v, 20, mode="edge"), k, "valid")
    return lambda z: np.interp(z, fine, v)


FRONT, REAR = -1.38, 1.28  # ejes: los mismos que usa la física del coche
CARS = {
    # largo delante y detrás del centro, semiancho, línea superior, luna y techo
    "berlina": dict(z=(-2.2, 2.3), w=0.9, top=[(-2.2, .7), (-1.9, .8), (-.95, .96), (0, .98), (1.5, 1.03), (2.0, 1.05), (2.3, 1.0)], base=(-1.02, 1.72), roof=(-.12, .92), high=1.45, belt=.94, back=.09),
    "compacto": dict(z=(-2.02, 1.95), w=.88, top=[(-2.02, .74), (-1.75, .86), (-1.0, 1.0), (0, 1.0), (1.5, 1.05), (1.95, 1.05)], base=(-1.12, 1.88), roof=(-.28, 1.5), high=1.5, belt=.96, back=.05),
    "familiar": dict(z=(-2.2, 2.34), w=.9, top=[(-2.2, .7), (-1.9, .8), (-.95, .96), (0, .98), (1.5, 1.02), (2.34, 1.02)], base=(-1.02, 2.27), roof=(-.12, 1.85), high=1.47, belt=.94, back=.05),
    "todocamino": dict(z=(-2.15, 2.2), w=.93, top=[(-2.15, .9), (-1.95, 1.02), (-1.0, 1.13), (0, 1.14), (1.5, 1.18), (2.2, 1.17)], base=(-1.1, 2.12), roof=(-.3, 1.72), high=1.7, belt=1.1, back=.05, sill=.27),
    "furgoneta": dict(z=(-2.2, 2.45), w=.96, top=[(-2.2, .92), (-1.95, 1.08), (-1.5, 1.2), (0, 1.22), (2.45, 1.22)], base=(-1.72, 2.44), roof=(-.92, 2.38), high=2.12, belt=1.18, back=.02, sill=.26, van=True),
    "clasico": dict(z=(-1.92, 1.84), w=.84, top=[(-1.92, .72), (-1.7, .86), (-1.0, .97), (0, .98), (1.2, 1.0), (1.6, .92), (1.84, .76)], base=(-.98, 1.36), roof=(-.42, .72), high=1.44, belt=.94, back=.05, old=True),
    "cupe": dict(z=(-2.22, 2.12), w=.93, top=[(-2.22, .62), (-1.9, .72), (-1.0, .86), (0, .88), (1.3, .96), (1.8, .97), (2.12, .92)], base=(-.86, 1.86), roof=(.12, .72), high=1.27, belt=.86, back=.05, two=True),
    "camioneta": dict(z=(-2.2, 2.4), w=.95, top=[(-2.2, .9), (-1.95, 1.02), (-1.0, 1.12), (0, 1.13), (2.4, 1.13)], base=(-1.12, .56), roof=(-.36, .4), high=1.72, belt=1.09, back=.05, sill=.28, two=True, bed=(.66, 2.3)),
}


def car(name, c, out):
    m, art = Mesh(), Art()
    z0, z1 = c["z"]
    w, sill, van = c["w"], c.get("sill", .2), c.get("van", False)
    H = 1.0
    top = curve(c["top"])

    def shell(p):
        x, y, z = p.T.copy()
        t = (y - sill) / (H - sill)
        f, r = np.clip(-(z + .9) / (-z0 - .9), 0, 1), np.clip((z - 1.1) / (z1 - 1.1), 0, 1)
        y2 = sill + t * (top(z) - sill) + .06 * f * (1 - t) + .1 * r ** 2 * (1 - t)
        side = 1 - .05 * np.clip(.35 - t, 0, 1) ** 1.4 - .085 * np.clip(t - .62, 0, 1) ** 1.5 * 2.2
        plan = 1 - .13 * f ** 2.6 - .085 * r ** 3
        x2 = x * side * plan
        # Hombro marcado y costado ligeramente cóncavo, para que la luz dibuje la chapa.
        x2 += np.sign(x) * (np.abs(x) > w * .9) * (.016 * np.exp(-((t - .74) / .07) ** 2) - .014 * np.exp(-((t - .42) / .14) ** 2)) * (1 - f) * (1 - r)
        bow = (np.abs(x) / w) ** 2.4
        z2 = z + f ** 3 * (.24 * bow + .2 * np.clip(t - .45, 0, 1) ** 2 * (.35 if van or c["high"] > 1.6 else 1.25) + .05 * np.clip(.25 - t, 0, 1)) - r ** 3 * (.13 * bow + .1 * np.clip(t - .7, 0, 1) + .05 * np.clip(.3 - t, 0, 1))
        y2 += .035 * (1 - (x / w) ** 2) * t
        return np.stack([x2, y2, z2], -1)
    m.box((-w, sill, z0), (w, H, z1), (.1, .1, .1), (14, 12, 56), shell, {"right": "side", "left": "side", "up": "top", "front": "front", "back": "rear"})

    b0, b1 = c["base"]; r0, r1 = c["roof"]; hi, lo = c["high"], c["belt"] - .1
    wb, wr = w * .93, w * (.83 if van else .69)

    def cabin(p):
        x, y, z = p.T.copy()
        t = np.clip((y - lo) / (hi - lo), 0, 1.0)
        s = (z - b0) / (b1 - b0)
        k = .78 * t + .22 * t ** 2.2
        hw = wb + (wr - wb) * k
        bow = (np.abs(x) / wb) ** 2
        zz = (b0 + (r0 - b0) * (.93 * t + .07 * t ** 3)) * (1 - s) + (b1 + (r1 - b1) * (t ** (1.0 if not van else 1.3))) * s
        zz += .12 * bow * (1 - s) ** 5 - .05 * bow * s ** 5
        ends = 1 - .06 * np.clip(1 - s * 6, 0, 1) - .05 * np.clip(s * 6 - 5, 0, 1)
        y2 = y - (.035 if not van else .012) * (2 * s - .9) ** 2 * t - .022 * bow * t ** 3
        return np.stack([x / wb * hw * ends, y2, zz], -1)
    m.box((-wb, lo, b0), (wb, hi, b1), (.09, .1, .09), (12, 10, 26), cabin, {"right": "cabin", "left": "cabin", "up": "roof", "front": "wind", "back": "back"}, skip=("down",))

    # Costado: puertas, tiradores, faldón, faros que doblan la esquina. u va del morro a la cola.
    U = lambda z: (z - z0) / (z1 - z0)
    V = lambda y: (y - sill) / (H - sill)
    doors = [(-1.0, .02), (.02, 1.02)] if not van else [(-1.12, -.1), (-.08, 1.0)]
    if c.get("two") or c.get("old"):
        doors = [(-.92, .3)] if not c.get("bed") else [(-1.0, .3)]
    for a, b in doors:
        art.line("seam", "side", [(U(a), 1), (U(a), V(.34)), (U(b), V(.34)), (U(b), 1)], 3.2, round_px=26)
        hx = b - .2
        art.poly("chrome" if name in ("berlina", "familiar", "clasico") else "trim", "side", [(U(hx - .09), V(.8)), (U(hx + .09), V(.8)), (U(hx + .09), V(.835)), (U(hx - .09), V(.835))], 210, 8)
        art.line("seam", "side", [(U(hx - .11), V(.785)), (U(hx + .11), V(.785))], 5, 120)
    art.poly("trim", "side", [(0, 0), (1, 0), (1, V(.26)), (0, V(.26))])
    art.line("seam", "side", [(U(FRONT) + .1, V(.3)), (U(REAR) - .1, V(.3))], 3, 150)
    if name in ("todocamino", "furgoneta", "camioneta"):
        art.poly("trim", "side", [(0, 0), (1, 0), (1, V(.38)), (0, V(.38))])
    art.line("seam", "side", [(U(FRONT - .52), V(.62)), (U(FRONT - .52), 0)], 2.6)
    art.line("seam", "side", [(U(REAR + .5), V(.66)), (U(REAR + .5), 0)], 2.6)
    art.line("seam", "side", [(U(1.42), V(.74)), (U(1.58), V(.74)), (U(1.58), V(.88)), (U(1.42), V(.88)), (U(1.42), V(.74))], 2.2, 200, 10)
    if not c.get("old"):
        art.poly("head", "side", [(0, V(.66)), (U(z0 + .42), V(.8)), (U(z0 + .3), V(.86)), (0, V(.86))], 255, 10)
    if not c.get("old"):
        art.poly("tail", "side", [(1, V(.66)), (U(z1 - .3), V(.76)), (U(z1 - .34), V(.92)), (1, V(.92))], 255, 10)
    art.poly("tail", "side", [(U(FRONT + .47), V(.7)), (U(FRONT + .55), V(.7)), (U(FRONT + .55), V(.72)), (U(FRONT + .47), V(.72))], 150)
    # Lunas laterales, con pilares y marco.
    g0, g1 = .055, .945 if not van else .3
    if van:
        art.poly("glass", "cabin", [(g0, .2), (.30, .2), (.30, .84), (g0 + .02, .84)], 255, 26)
        art.line("trim", "cabin", [(g0 - .008, .18), (.306, .18), (.306, .86), (g0 + .012, .86), (g0 - .008, .18)], 7, round_px=26)
        art.line("seam", "cabin", [(.335, 0), (.335, .93), (.02, .93)], 3, round_px=20)
        art.line("seam", "cabin", [(.345, 0), (.345, .93), (.62, .93), (.62, 0)], 3, round_px=20)
        art.line("seam", "cabin", [(.345, .1), (.98, .1)], 5, 170)
    else:
        art.poly("trim", "cabin", [(g0 - .02, .15), (g1 + .015, .15), (g1 - .005, .9), (g0 + .01, .9)], 255, 40)
        cut = [g0, .455, .485, .8, .815, g1] if name != "compacto" else [g0, .47, .5, .84, .855, g1]
        if c.get("two") or c.get("old"):
            cut = [g0, .58, .61, g1] if not c.get("bed") else [g0, .84, .86, g1]
        for a, b in zip(cut[::2], cut[1::2]):
            art.poly("glass", "cabin", [(a, .19), (b, .19), (b, .86), (a + (.01 if a == g0 else 0), .86)], 255, 22)
        art.line("seam", "cabin", [((cut[1] + cut[2]) / 2, 0), ((cut[1] + cut[2]) / 2, .95)], 3)
        art.line("chrome", "cabin", [(g0 - .02, .145), (g1 + .015, .145)], 5, 220 if name in ("berlina", "familiar", "clasico") else 0)
        art.line("seam", "cabin", [(.02, .955), (.98, .955)], 3, 130)
    art.poly("trim", "wind", [(.05, .1), (.95, .1), (.93, .95), (.07, .95)], 255, 36)
    art.poly("glass", "wind", [(.07, .17), (.93, .17), (.91, .92), (.09, .92)], 255, 30)
    for a, b in ((.12, .5), (.5, .86)):
        art.line("trim", "wind", [(a, .17), (b, .2)], 5)
    if not van:
        art.poly("trim", "back", [(.09, .2), (.91, .2), (.88, .93), (.12, .93)], 255, 24)
        art.poly("glass", "back", [(.11, .25), (.89, .25), (.86, .9), (.14, .9)], 255, 20)
        art.line("tail", "back", [(.42, .915), (.58, .915)], 4)
    else:
        for a, b in ((.1, .47), (.53, .9)):
            art.poly("trim", "back", [(a - .01, .33), (b + .01, .33), (b + .01, .9), (a - .01, .9)], 255, 16)
            art.poly("glass", "back", [(a + .01, .37), (b - .01, .37), (b - .01, .86), (a + .01, .86)], 255, 14)
        art.line("seam", "back", [(.5, 0), (.5, 1)], 3)
    # Capó y maletero.
    ht, hc = U(z0 + .3), U(b0 + .1)
    art.line("seam", "top", [(ht, .12), (hc, .07), (hc, .93), (ht, .88), (ht, .12)], 3.4, round_px=40)
    art.poly("trim", "top", [(hc + .004, .06), (hc + .06, .06), (hc + .06, .94), (hc + .004, .94)])
    for v in (.3, .7):
        art.line("seam", "top", [(ht + .02, v), (hc, v + (.06 if v < .5 else -.06))], 2.2, 70)
    if c.get("bed"):
        # Caja: lona oscura con costuras y el portón marcado.
        a, b = c["bed"]
        art.poly("trim", "top", [(U(a), .09), (U(b), .09), (U(b), .91), (U(a), .91)], 255, 18)
        for z in np.linspace(a, b, 5)[1:-1]:
            art.line("seam", "top", [(U(z), .1), (U(z), .9)], 4)
        art.line("seam", "side", [(U(.6), 1), (U(.6), V(.4))], 3.4)
    if name in ("berlina", "clasico", "cupe"):
        art.line("seam", "top", [(1, .1), (U(b1 + .04), .1), (U(b1 + .04), .9), (1, .9)], 3.4, round_px=24)
    # Frente.
    tall = c["high"] > 1.6
    F = lambda y: (y - sill) / (H - sill)
    old = c.get("old", False)
    for s in (0, 1):
        X = (lambda u: u) if s == 0 else (lambda u: 1 - u)
        if old:
            ring = lambda rx, ry: [(X(.17 + rx * np.cos(a)), F(.72) + ry * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 28)[:-1]]
            art.poly("chrome", "front", ring(.125, .165))
            art.poly("head", "front", ring(.1, .132))
            art.poly("chrome", "rear", [(X(.08), F(.6)), (X(.19), F(.6)), (X(.19), F(.82)), (X(.08), F(.82))], 255, 14)
            art.poly("tail", "rear", [(X(.095), F(.62)), (X(.175), F(.62)), (X(.175), F(.8)), (X(.095), F(.8))], 255, 12)
            continue
        art.poly("head", "front", [(X(-.01), F(.68)), (X(.24), F(.66)), (X(.3), F(.71)), (X(.27), F(.79)), (X(-.01), F(.88))], 255, 12)
        art.line("trim", "front", [(X(.0), F(.665)), (X(.25), F(.645)), (X(.315), F(.71))], 5)
        art.poly("trim", "front", [(X(.05), F(.34)), (X(.22), F(.34)), (X(.18), F(.5)), (X(.04), F(.5))], 255, 14)
        art.poly("head", "front", [(X(.09), F(.4)), (X(.15), F(.4)), (X(.14), F(.45)), (X(.09), F(.45))], 150, 8)
        art.poly("tail", "rear", [(X(-.01), F(.66)), (X(.2), F(.7)), (X(.27), F(.76)), (X(.27), F(.86)), (X(-.01), F(.93))], 255, 12)
        art.poly("trim", "rear", [(X(.05), F(.36)), (X(.13), F(.36)), (X(.13), F(.4)), (X(.05), F(.4))], 200, 6)
    if old:
        for y, half in ((.7, .16), (.66, .13), (.62, .1)):
            art.line("chrome", "front", [(.5 - half, F(y)), (.5 + half, F(y))], 6, 240)
        for tile in ("front", "rear"):
            art.poly("chrome", tile, [(.02, F(.41)), (.98, F(.41)), (.98, F(.5)), (.02, F(.5))], 255, 12)
    else:
        art.poly("trim", "front", [(.32, F(.6)), (.68, F(.6)), (.7, F(.77)), (.3, F(.77))], 255, 16)
        for i in range(5):
            y = F(.625 + i * .029)
            art.line("chrome", "front", [(.325, y), (.675, y)], 2.4, 90)
        art.line("chrome", "front", [(.3, F(.775)), (.7, F(.775))], 5, 230)
    if not old:
        art.poly("trim", "front", [(.26, F(.3)), (.74, F(.3)), (.7, F(.47)), (.3, F(.47))], 255, 18)
    art.poly("trim", "front", [(0, 0), (1, 0), (1, F(.27)), (0, F(.27))])
    art.poly("trim", "rear", [(0, 0), (1, 0), (1, F(.38)), (0, F(.38))])
    art.line("seam", "rear", [(.08, F(.56)), (.92, F(.56))], 3.4)
    art.line("seam", "rear", [(.12, F(.56)), (.12, 1), ], 3)
    art.line("seam", "rear", [(.88, F(.56)), (.88, 1)], 3)
    if not van:
        art.line("chrome", "rear", [(.27, F(.79)), (.73, F(.79))], 5, 170)
    art.save(f"{out}/{name}")

    # Piezas sueltas: retrovisores, bajos, pasos de rueda y escape.
    for s in (-1, 1):
        at = np.array([s * (wb + .07), c["belt"] + .1, b0 + .52 if not van else b0 + .34])
        m.box((-.1, -.062, -.05), (.1, .062, .055), .035, (2, 2, 2), lambda p: p * [1, 1 - .2 * 0, 1] + at, {})
        m.box((-.075, -.045, .05), (.075, .045, .058), .003, (1, 1, 1), lambda p: p + at, {}, "mirror")
        m.box((-.06, -.02, -.02), (.06, .02, .02), .01, (1, 1, 1), lambda p: p + at - [s * .1, .06, 0], {}, "black")
        for z in (FRONT, REAR):
            m.lathe("black", [(s * .5, .02), (s * .5, .425), (s * (w * .965), .425)], 30, center=(0, .34, z), arc=1.75)
    m.box((-w * .84, sill - .03, z0 + .2), (w * .84, sill + .12, z1 - .2), .02, (2, 1, 2), lambda p: p, {}, "black")
    m.box((.4, .2, z1 - .22), (.5, .26, z1 - .03), .02, (1, 1, 1), lambda p: p, {}, "chrome")
    if not van and not c.get("old"):
        m.box((-.02, hi - .1, r1 - .2), (.02, hi + .015, r1 - .08), .015, (1, 1, 1), lambda p: p + np.stack([p[:, 0] * 0, p[:, 0] * 0, np.clip(p[:, 1] - hi, -1, 1) * .8], -1), {}, "black")
    return m.write(f"{out}/{name}.glb")


def bus(out):
    """Autobús urbano de piso bajo, 10,2 m."""
    m, art = Mesh(), Art()
    z0, z1, w, sill, hi = -5.1, 5.1, 1.24, .3, 3.0

    def bend(p):
        x, y, z = p.T.copy()
        t = (y - sill) / (hi - sill)
        f, r = np.clip(-(z + 4.2) / .9, 0, 1), np.clip((z - 4.4) / .7, 0, 1)
        z2 = z + f ** 2 * (.2 * (np.abs(x) / w) ** 2.5 + .3 * np.clip(t - .32, 0, 1) ** 1.3) - r ** 2 * .07 * (np.abs(x) / w) ** 2
        x2 = x * (1 - .035 * np.clip(t - .4, 0, 1)) * (1 - .03 * f ** 2)
        return np.stack([x2, y, z2], -1)
    m.box((-w, sill, z0), (w, hi, z1), .13, (12, 16, 50), bend, {"right": "side", "left": "cabin2", "up": "top", "front": "front", "back": "rear"} | {"left": "cabin"})
    U = lambda z: (z - z0) / (z1 - z0)
    V = lambda y: (y - sill) / (hi - sill)
    for tile, doors in (("side", [(-4.42, -3.25), (.1, 1.35)]), ("cabin", [])):
        px = 1.0 if tile == "side" else .75
        art.poly("trim", tile, [(U(-4.75), V(1.2)), (U(4.75), V(1.2)), (U(4.75), V(2.55)), (U(-4.75), V(2.55))], 255, 14)
        edges = np.linspace(-4.7, 4.7, 9)
        for a, b in zip(edges[:-1], edges[1:]):
            art.poly("glass", tile, [(U(a + .035), V(1.25)), (U(b - .035), V(1.25)), (U(b - .035), V(2.5)), (U(a + .035), V(2.5))], 255, 10)
            art.line("trim", tile, [(U(a), V(2.12)), (U(b), V(2.12))], 3, 200)
        for a, b in doors:
            art.poly("trim", tile, [(U(a), V(.36)), (U(b), V(.36)), (U(b), V(2.55)), (U(a), V(2.55))], 255, 10)
            mid = (a + b) / 2
            for c, d in ((a, mid), (mid, b)):
                art.poly("glass", tile, [(U(c + .06), V(.5)), (U(d - .05), V(.5)), (U(d - .05), V(2.45)), (U(c + .06), V(2.45))], 255, 10)
        art.poly("trim", tile, [(0, 0), (1, 0), (1, V(.42)), (0, V(.42))])
        for z in (-3.9 if tile == "cabin" else -2.2, -.9, 2.0, 3.4, 4.3):
            art.line("seam", tile, [(U(z), V(.42)), (U(z), V(1.12))], 2.6 * px)
        art.line("seam", tile, [(U(-4.8), V(1.12)), (U(4.9), V(1.12))], 2.6 * px)
        for z in np.linspace(-4.4, 4.4, 5):
            art.poly("tail", tile, [(U(z), V(.5)), (U(z + .1), V(.5)), (U(z + .1), V(.54)), (U(z), V(.54))], 130)
    art.poly("trim", "front", [(.05, V(1.02)), (.95, V(1.02)), (.93, V(2.93)), (.07, V(2.93))], 255, 34)
    art.poly("glass", "front", [(.08, V(1.12)), (.92, V(1.12)), (.9, V(2.5)), (.1, V(2.5))], 255, 26)
    for a, b in ((.14, .48), (.52, .86)):
        art.line("trim", "front", [(a, V(1.13)), (b, V(1.2))], 6)
    for s in (0, 1):
        X = (lambda u: u) if s == 0 else (lambda u: 1 - u)
        art.poly("head", "front", [(X(.06), V(.62)), (X(.27), V(.62)), (X(.3), V(.7)), (X(.27), V(.84)), (X(.05), V(.84))], 255, 16)
        art.poly("tail", "rear", [(X(.05), V(.75)), (X(.13), V(.75)), (X(.13), V(1.35)), (X(.05), V(1.35))], 255, 10)
        art.poly("tail", "rear", [(X(.1), V(2.75)), (X(.18), V(2.75)), (X(.18), V(2.82)), (X(.1), V(2.82))], 200)
    art.poly("trim", "front", [(0, 0), (1, 0), (1, V(.46)), (0, V(.46))])
    art.line("seam", "front", [(.04, V(.56)), (.96, V(.56))], 3)
    art.poly("trim", "rear", [(.12, V(1.6)), (.88, V(1.6)), (.88, V(2.6)), (.12, V(2.6))], 255, 20)
    art.poly("glass", "rear", [(.14, V(1.66)), (.86, V(1.66)), (.86, V(2.54)), (.14, V(2.54))], 255, 18)
    art.poly("trim", "rear", [(.18, V(.65)), (.82, V(.65)), (.82, V(1.4)), (.18, V(1.4))], 160, 10)
    for i in range(9):
        art.line("seam", "rear", [(.2, V(.7 + i * .08)), (.8, V(.7 + i * .08))], 4)
    art.poly("trim", "rear", [(0, 0), (1, 0), (1, V(.48)), (0, V(.48))])
    art.save(f"{out}/autobus")
    # Aire acondicionado y baterías sobre el techo, espejos y pasos de rueda.
    for a, b, h in ((-3.6, -1.4, .24), (-.6, 1.0, .2), (1.6, 4.3, .3)):
        m.box((-.86, hi - .05, a), (.86, hi + h, b), .08, (4, 2, 6), lambda p: p, {})
    for s in (-1, 1):
        m.box((-.07, -.2, -.06), (.07, .2, .06), .05, (1, 2, 1), lambda p: p + [s * (w + .2), 2.15, z0 - .02], {}, "black")
        m.box((-.12, -.02, -.02), (.12, .02, .02), .012, (1, 1, 1), lambda p: p + [s * (w + .08), 2.36, z0 + .06], {}, "black")
        for z in (-2.75, 2.65):
            m.lathe("black", [(s * .8, .02), (s * .8, .575), (s * (w - .015), .575)], 30, center=(0, .48, z), arc=1.7)
    m.box((-w * .9, sill - .05, z0 + .3), (w * .9, sill + .1, z1 - .3), .02, (2, 1, 2), lambda p: p, {}, "black")
    return m.write(f"{out}/autobus.glb")


def wheel(path, r, width, spokes, truck=False):
    """Rueda con el eje en X y la cara buena hacia +X."""
    m = Mesh()
    h, rim = width / 2, r * (.66 if not truck else .6)
    tire = [(h * .55, rim), (h * .85, rim * 1.06), (h, r * .86), (h * .93, r * .96), (h * .72, r), (-h * .72, r), (-h * .93, r * .96), (-h, r * .86), (-h * .6, rim)]
    m.lathe("rubber", tire, 40)
    m.lathe("rim", [(h * .55, rim), (h * .62, rim * .97), (h * .3, rim * .9), (-h * .8, rim * .88)], 40)
    m.lathe("black", [(-h * .1, rim * .9), (-h * .1, .01)], 24)
    m.lathe("disc", [(0, rim * .74), (h * .06, rim * .74), (h * .06, .02)], 28)
    face = h * .5
    m.lathe("rim", [(face * .7, r * .19), (face * 1.02, r * .17), (face * 1.12, r * .1), (face * 1.12, .001)], 24)
    for i in range(spokes):
        for off in ((-.13, .13) if not truck else (0,)):
            a = 2 * np.pi * i / spokes + off
            c, s = np.cos(a), np.sin(a)
            wide = r * (.05 if not truck else .1)

            def turn(p, c=c, s=s):
                x, y, z = p.T
                y2 = y
                k = (y - r * .12) / (rim * .94 - r * .12)
                z2 = z * (1.25 - .45 * k)
                x2 = x + face * (.62 + .22 * np.sin(np.clip(k, 0, 1) * np.pi)) + h * .02
                return np.stack([x2, y2 * c - z2 * s, y2 * s + z2 * c], -1)
            m.box((-h * .12, r * .12, -wide), (h * .12, rim * .94, wide), .008, (1, 4, 1), turn, {}, "rim")
    for i in range(5):
        a = 2 * np.pi * i / 5 + .3
        m.lathe("disc", [(face * 1.02, r * .018), (face * 1.17, r * .018), (face * 1.17, .001)], 8, center=(0, np.cos(a) * r * .12, np.sin(a) * r * .12))
    return m.write(path)


if __name__ == "__main__":
    out = sys.argv[1]
    only = sys.argv[2:]
    for name, spec in CARS.items():
        if only and name not in only:
            continue
        print(name, car(name, spec, out))
    if only:
        sys.exit()
    print("autobus", bus(out))
    print("rueda", wheel(f"{out}/rueda.glb", .34, .23, 5))
    print("rueda_bus", wheel(f"{out}/rueda_bus.glb", .48, .3, 8, True))
