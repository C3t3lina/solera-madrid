#!/usr/bin/env python3
"""Importa calles y huellas de edificios desde Overpass/OSM.

No descarga nombres de comercios. La geometría OSM es ODbL: quien ejecute
--fetch debe mantener la atribución en CREDITS.md y README.md.
El JSON de ejemplo del repositorio es sintético y no es dato de OSM.
"""

from __future__ import annotations

import argparse
import json
import sys
import urllib.request
from pathlib import Path

OVERPASS = "https://overpass-api.de/api/interpreter"
# Centro aproximado: Sol / Gran Vía. El bbox es pequeño a propósito.
DEFAULT_BBOX = (40.414, -3.710, 40.426, -3.692)  # sur, oeste, norte, este


def fetch_overpass(bbox: tuple[float, float, float, float]) -> dict:
    south, west, north, east = bbox
    query = f"""
[out:json][timeout:60];
(
  way["highway"]({south},{west},{north},{east});
  way["building"]({south},{west},{north},{east});
);
out body;
>;
out skel qt;
"""
    request = urllib.request.Request(
        OVERPASS,
        data=query.encode("utf-8"),
        headers={"User-Agent": "SoleraOSMImport/0.1 (educational prototype)"},
    )
    with urllib.request.urlopen(request, timeout=90) as response:
        return json.loads(response.read().decode("utf-8"))


def parse_overpass(data: dict) -> dict:
    nodes = {}
    for element in data.get("elements", []):
        if element.get("type") == "node":
            nodes[element["id"]] = (element.get("lat"), element.get("lon"))
    roads = []
    buildings = []
    for element in data.get("elements", []):
        if element.get("type") != "way":
            continue
        tags = element.get("tags") or {}
        coords = [_latlon(nodes.get(node_id)) for node_id in element.get("nodes", [])]
        coords = [c for c in coords if c is not None]
        if len(coords) < 2:
            continue
        if "highway" in tags:
            roads.append(
                {
                    "id": element.get("id"),
                    "highway": tags.get("highway"),
                    "name": tags.get("name", ""),
                    "points": coords,
                }
            )
            continue
        if "building" in tags:
            levels = tags.get("building:levels")
            height = tags.get("height")
            buildings.append(
                {
                    "id": element.get("id"),
                    "building": tags.get("building", "yes"),
                    "levels": _number(levels),
                    "height_m": _number(height),
                    "footprint": coords,
                }
            )
    return {
        "source": "OpenStreetMap contributors",
        "license": "ODbL-1.0",
        "note": "Geometría de calles y edificios. Sin nombres de locales ni marcas.",
        "roads": roads,
        "buildings": buildings,
    }


def write_layout(parsed: dict, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(parsed, ensure_ascii=False, indent=2), encoding="utf-8")


def _latlon(pair):
    if not pair or pair[0] is None or pair[1] is None:
        return None
    return [pair[0], pair[1]]


def _number(value):
    if value is None:
        return None
    try:
        return float(str(value).split(";")[0].strip())
    except ValueError:
        return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Importa un recorte OSM a JSON de Solera")
    parser.add_argument("--input", type=Path, help="JSON de Overpass ya descargado")
    parser.add_argument("--fetch", action="store_true", help="Pide el bbox a Overpass")
    parser.add_argument("--output", type=Path, default=Path("tools/osm/out/centro.json"))
    args = parser.parse_args()
    if args.fetch:
        raw = fetch_overpass(DEFAULT_BBOX)
    elif args.input:
        raw = json.loads(args.input.read_text(encoding="utf-8"))
    else:
        parser.error("indica --input o --fetch")
        return 2
    parsed = parse_overpass(raw)
    write_layout(parsed, args.output)
    print(f"calles={len(parsed['roads'])} edificios={len(parsed['buildings'])} -> {args.output}")
    print("Atribución ODbL: © colaboradores de OpenStreetMap")
    return 0


if __name__ == "__main__":
    sys.exit(main())
