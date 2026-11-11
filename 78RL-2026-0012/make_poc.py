"""Recreate the upstream one-index glTF regression asset and a valid control."""

import argparse
import base64
import json
import pathlib
import struct


def make_model(indices: tuple[int, ...]) -> bytes:
    """Encode a LINE_LOOP with three vertices and the given 16-bit indices."""
    positions = struct.pack("<9f", 0, 0, 0, 1, 0, 0, 0, 1, 0)
    index_bytes = struct.pack(f"<{len(indices)}H", *indices)
    buffer = (positions + index_bytes).ljust(40, b"\0")
    model = {
        "asset": {"version": "2.0", "generator": "handwritten regression fixture"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0}],
        "meshes": [{
            "name": "LineLoop",
            "primitives": [{
                "attributes": {"POSITION": 0},
                "indices": 1,
                "mode": 2,
            }],
        }],
        "accessors": [{
            "bufferView": 0,
            "byteOffset": 0,
            "componentType": 5126,
            "count": 3,
            "type": "VEC3",
            "min": [0.0, 0.0, 0.0],
            "max": [1.0, 1.0, 0.0],
        }, {
            "bufferView": 1,
            "byteOffset": 0,
            "componentType": 5123,
            "count": len(indices),
            "type": "SCALAR",
            "min": [min(indices)],
            "max": [max(indices)],
        }],
        "bufferViews": [{
            "buffer": 0,
            "byteOffset": 0,
            "byteLength": 36,
            "target": 34962,
        }, {
            "buffer": 0,
            "byteOffset": 36,
            "byteLength": len(index_bytes),
            "target": 34963,
        }],
        "buffers": [{
            "byteLength": len(buffer),
            "uri": ("data:application/octet-stream;base64,"
                    + base64.b64encode(buffer).decode("ascii")),
        }],
    }
    return (json.dumps(model, indent=4, ensure_ascii=False) + "\n").encode()


def main() -> None:
    """Write both deterministic, separately inspectable inputs to a directory."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output_dir", type=pathlib.Path)
    output_dir = parser.parse_args().output_dir
    output_dir.mkdir(parents=True, exist_ok=True)
    (output_dir / "poc.gltf").write_bytes(make_model((0,)))
    (output_dir / "control.gltf").write_bytes(make_model((0, 1)))


if __name__ == "__main__":
    main()
