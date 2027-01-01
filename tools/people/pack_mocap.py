#!/usr/bin/env python3
"""Empaqueta movimientos capturados de Microsoft Rocketbox (MIT) para que los hornee AnimationBaker.

Uso: python3 tools/people/pack_mocap.py <carpeta con los clips en .glb> <hombre.glb> <mujer.glb> assets/models/characters/mocap/rocketbox.bin
Para añadir clips a los que ya hay, sin volver a convertirlos todos: pack_mocap.py <carpeta> --sumar assets/models/characters/mocap/rocketbox.bin
Los clips salen de Assets/Animations del repositorio de Rocketbox, convertidos con FBX2glTF; los dos cuerpos dan la pose de reposo.
De los reposos y charlas largas se elige el tramo que mejor cierra el bucle. En los que andan se quita el avance, se anota su
velocidad y se empieza siempre por el mismo pie, para que al mezclar dos ritmos las piernas no se crucen.
Archivo: largo de la cabecera (uint32), cabecera JSON y, por clip, giros globales (int16) y cadera (float32).
"""
import glob, json, os, struct, sys
import numpy as np

BONES = {"pelvis": "Bip01 Pelvis", "spine_01": "Bip01 Spine", "spine_02": "Bip01 Spine1", "spine_03": "Bip01 Spine2", "neck_01": "Bip01 Neck", "Head": "Bip01 Head"}
for tail, side in (("_l", "L"), ("_r", "R")):
    for a, b in (("clavicle", "Clavicle"), ("upperarm", "UpperArm"), ("lowerarm", "Forearm"), ("hand", "Hand"), ("thigh", "Thigh"), ("calf", "Calf"), ("foot", "Foot"), ("ball", "Toe0")):
        BONES[a + tail] = f"Bip01 {side} {b}"
    for i, finger in enumerate(("thumb", "index", "middle", "ring", "pinky")):
        for j in range(3):
            BONES[f"{finger}_0{j + 1}{tail}"] = f"Bip01 {side} Finger{i}{'' if j == 0 else j}"
NAMES = list(BONES)


def read(path):
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[20:20 + size]), raw[28 + size:]


def values(doc, blob, index):
    a = doc["accessors"][index]; v = doc["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(blob, "<f4", a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0); bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def turn(q, v):
    u = q[..., :3]; t = 2 * np.cross(u, v)
    return v + q[..., 3:] * t + np.cross(u, t)


def world(doc, blob, times=None):
    """Giro y posición globales de cada nodo en cada instante; sin tiempos, la pose de reposo."""
    nodes = doc["nodes"]; count = 1 if times is None else len(times)
    rot = {}; pos = {}
    for i, n in enumerate(nodes):
        rot[i] = np.tile(np.array(n.get("rotation", [0, 0, 0, 1]), float), (count, 1))
        pos[i] = np.tile(np.array(n.get("translation", [0, 0, 0]), float), (count, 1))
    if times is not None:
        clip = doc["animations"][0]
        for c in clip["channels"]:
            s = clip["samplers"][c["sampler"]]; t = values(doc, blob, s["input"])[:, 0]; v = values(doc, blob, s["output"]).astype(float)
            kind = c["target"]["path"]; i = c["target"]["node"]
            if kind == "rotation":
                for k in range(1, len(v)):
                    if np.dot(v[k], v[k - 1]) < 0: v[k] *= -1
            if kind in ("rotation", "translation"):
                out = np.stack([np.interp(times, t, v[:, k]) for k in range(v.shape[1])], -1)
                if kind == "rotation": rot[i] = out / np.linalg.norm(out, axis=1, keepdims=True)
                else: pos[i] = out
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    R, P = {}, {}
    def solve(i):
        if i in R: return
        if i not in parent: R[i], P[i] = rot[i], pos[i]; return
        solve(parent[i]); p = parent[i]
        R[i] = mul(R[p], rot[i]); P[i] = P[p] + turn(R[p], pos[i])
    for i in range(len(nodes)): solve(i)
    index = {n.get("name"): i for i, n in enumerate(nodes)}
    return np.stack([R[index[BONES[b]]] for b in NAMES], 1), np.stack([P[index[BONES[b]]] for b in NAMES], 1)


def blend(a, b, w):
    b = np.where((a * b).sum(-1, keepdims=True) < 0, -b, b)
    q = a * (1 - w) + b * w
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def main():
    folder = sys.argv[1]; out = sys.argv[-1]
    if sys.argv[2] == "--sumar":
        old = open(out, "rb").read()
        size = struct.unpack("<I", old[:4])[0]
        head = json.loads(old[4:4 + size]); data = old[4 + size:]
        assert head["bones"] == NAMES
    else:
        head = {"bones": NAMES, "rest": {}, "clips": {}}; data = b""
        for key, path in (("m", sys.argv[2]), ("f", sys.argv[3])):
            R, P = world(*read(path))
            head["rest"][key] = [[round(float(x), 6) for x in (*P[0, i], *R[0, i])] for i in range(len(NAMES))]
    for path in sorted(glob.glob(folder + "/*.glb")):
        name = os.path.basename(path)[:-4]
        if "__" in name or name in head["clips"]: continue
        doc, blob = read(path)
        clip = doc["animations"][0]
        total = max(values(doc, blob, clip["samplers"][c["sampler"]]["input"])[-1, 0] for c in clip["channels"])
        moving = "walk" in name or "run" in name
        gesture = any(w in name for w in ("look", "scratch", "touch", "shake", "yawn", "stretch", "dust", "cough", "roll", "move_leg", "laugh", "shrug", "thoughtful"))
        fps = 30 if moving else 15
        frames = int(round(total * fps))
        R, P = world(doc, blob, np.linspace(0, total, frames + 1))
        hips = P[:, 0].copy(); speed = 0.0
        if moving:
            drift = hips[-1] - hips[0]; drift[1] = 0
            speed = float(np.linalg.norm(drift) / total)
            hips -= np.linspace(0, 1, frames + 1)[:, None] * drift
            foot = P[:, NAMES.index("foot_l")] - P[:, 0]
            first = int(np.argmax(foot[:-1, 2]))
            R, hips = np.roll(R[:-1], -first, 0), np.roll(hips[:-1], -first, 0)
        elif not gesture and frames > 13 * fps:
            # El par de instantes más parecidos separados entre 9 y 13 segundos.
            best = (1e9, 0, 0); core = R[:, :22]
            for a in range(0, frames - 9 * fps, 2):
                for b in range(a + 9 * fps, min(frames, a + 13 * fps), 2):
                    gap = (1 - np.abs((core[a] * core[b]).sum(-1))).sum() + np.abs(hips[a] - hips[b]).sum() * 2
                    if gap < best[0]: best = (gap, a, b)
            R, hips = R[best[1]:best[2]], hips[best[1]:best[2]]
        if not moving and not gesture:
            # El final se funde con el principio.
            k = int(0.7 * fps)
            for i in range(k):
                w = (i + 1) / (k + 1); w = w * w * (3 - 2 * w)
                j = len(R) - k + i
                hips[j] = hips[j] * (1 - w) + hips[0] * w
                R[j] = blend(R[j], R[0], w)
        hips[:, [0, 2]] -= hips[:, [0, 2]].mean(0) if moving else hips[0, [0, 2]]
        head["clips"][name] = {"at": len(data), "frames": len(R), "fps": fps, "speed": round(speed, 3)}
        data += np.round(R * 32767).astype("<i2").tobytes() + hips.astype("<f4").tobytes()
        print(name, len(R), "%.2f m/s" % speed)
    text = json.dumps(head, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    open(out, "wb").write(struct.pack("<I", len(text)) + text + data)
    print(out, len(data) // 1024, "KB")


main()
