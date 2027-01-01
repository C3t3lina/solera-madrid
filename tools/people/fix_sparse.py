"""Da a cada blend shape su propio bufferView, con el tamaño exacto.

En los .glb de algunas personas, todas las formas compartían un mismo trozo del archivo. Godot 4.7 lo acepta;
Godot 4.8 da «Sparse indices buffer view size did not exactly match the expected size».
Los datos no cambian: solo se da a cada forma su propio trozo, con el largo justo. Uso: python3 tools/people/fix_sparse.py
"""
import glob
import json
import struct

SIZES = {5121: 1, 5123: 2, 5125: 4}


COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def fix(path: str) -> int:
    raw = open(path, "rb").read()
    length = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20:20 + length])
    rest = raw[20 + length:]
    views = doc["bufferViews"]
    changed = 0
    for accessor in doc.get("accessors", []):
        if "sparse" not in accessor:
            continue
        sparse = accessor["sparse"]
        sizes = {
            "indices": SIZES[sparse["indices"]["componentType"]] * sparse["count"],
            "values": SIZES.get(accessor["componentType"], 4) * COMPONENTS[accessor["type"]] * sparse["count"],
        }
        for part, exact in sizes.items():
            ref = sparse[part]
            view = views[ref["bufferView"]]
            if view["byteLength"] == exact and ref.get("byteOffset", 0) == 0:
                continue
            # Un trozo propio para cada uno, sobre los mismos bytes del archivo.
            own = {"buffer": view["buffer"], "byteOffset": view.get("byteOffset", 0) + ref.get("byteOffset", 0), "byteLength": exact}
            assert own["byteOffset"] + exact <= view.get("byteOffset", 0) + view["byteLength"], path
            views.append(own)
            ref["bufferView"] = len(views) - 1
            ref["byteOffset"] = 0
            changed += 1
    if changed:
        text = json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode()
        text += b" " * (-len(text) % 4)
        body = struct.pack("<II", len(text), 0x4E4F534A) + text + rest
        open(path, "wb").write(raw[:8] + struct.pack("<I", 12 + len(body)) + body)
    return changed


if __name__ == "__main__":
    total = 0
    for name in sorted(glob.glob("assets/models/**/*.glb", recursive=True)):
        total += fix(name)
    print("ajustados", total)
