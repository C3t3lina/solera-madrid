#!/usr/bin/env python3
"""Comprueba el parser OSM con un fixture sintético, sin red."""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_osm  # noqa: E402


def main() -> int:
    sample = json.loads(Path(__file__).with_name("sample_synthetic.json").read_text(encoding="utf-8"))
    parsed = import_osm.parse_overpass(sample)
    assert len(parsed["roads"]) == 1, parsed["roads"]
    assert parsed["roads"][0]["name"] == "Calle de Prueba"
    assert len(parsed["roads"][0]["points"]) == 3
    assert len(parsed["buildings"]) == 1
    building = parsed["buildings"][0]
    assert building["levels"] == 6.0
    assert "footprint" in building and len(building["footprint"]) == 5
    blob = json.dumps(parsed)
    assert "shop" not in blob
    assert "Tienda Inventada" not in blob
    assert parsed["license"] == "ODbL-1.0"
    print("PASS osm_parser_sintetico")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as exc:
        print("FAIL osm_parser_sintetico", exc)
        raise SystemExit(1)
