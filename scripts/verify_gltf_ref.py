#!/usr/bin/env python3
"""Independent Python reference verification for glTF 2.0 / GLB v2 binary framing."""

import json
import struct


def build_triangle_glb() -> bytes:
    # 3 vertices * 3 floats = 36 bytes, 3 uint16 indices = 6 bytes (padded to 8)
    positions = struct.pack("<9f", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0)
    indices = struct.pack("<3H2x", 0, 1, 2)
    bin_chunk = positions + indices
    doc = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": "Triangle"}],
        "meshes": [{
            "name": "TriMesh",
            "primitives": [{"attributes": {"POSITION": 0}, "indices": 1}],
        }],
        "buffers": [{"byteLength": len(bin_chunk)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": 36},
            {"buffer": 0, "byteOffset": 36, "byteLength": 6},
        ],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"},
            {"bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"},
        ],
    }
    json_bytes = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    json_pad = (-len(json_bytes)) % 4
    json_bytes += b" " * json_pad
    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunk)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    c0 = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    c1 = struct.pack("<II", len(bin_chunk), 0x004E4942) + bin_chunk
    return header + c0 + c1


def main() -> int:
    glb = build_triangle_glb()
    magic, ver, total = struct.unpack_from("<III", glb, 0)
    assert magic == 0x46546C67
    assert ver == 2
    assert total == len(glb)
    assert total % 4 == 0
    print(f"verify_gltf_ref OK: glb_bytes={total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
