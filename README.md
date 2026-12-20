<div align="center">
  <img src="docs/assets/logo.svg" width="96" height="96" alt="moongltf logo">
  <h1>moongltf</h1>
  <p>Read glTF 2.0 JSON and GLB v2 containers into typed scenes, PBR materials, skins and animation clips.<br>Inspect every buffer through typed accessors, then encode a document back to a self-contained GLB.</p>
  <p>
    <a href="https://moonbitstack.github.io/moongltf/"><b>Home</b></a> &middot;
    <a href="https://moonbitstack.github.io/moongltf/guide.html"><b>Guide</b></a> &middot;
    <a href="https://moonbitstack.github.io/moongltf/api.html"><b>API</b></a> &middot;
    <a href="https://moonbitstack.github.io/moongltf/inspector.html"><b>Inspector</b></a> &middot;
    <a href="https://mooncakes.io/docs/moonbitstack/moongltf"><b>mooncakes</b></a>
  </p>
</div>

## Install

```bash
moon add moonbitstack/moongltf
```

Import the root package as `@moongltf` in `moon.pkg`:

```text
import {
  "moonbitstack/moongltf",
}
```

## Quick Start

```moonbit
test "readme_quick_start" {
  let glb = @moongltf.sample_triangle_glb()
  let gltf = @moongltf.load_glb(glb[:])
  let positions = @moongltf.read_accessor_f32(gltf, 0)
  let indices = @moongltf.read_accessor_u16(gltf, 1)
  assert_eq(positions.length(), 9)
  assert_eq(indices, [0, 1, 2])
}
```

`sample_triangle_glb()` encodes an in-memory GLB with one triangle mesh, a PBR material, a skin and one animation channel, so the example exercises the encoder, the container reader and the typed accessors together.

## What it does

| Area | What you get |
|:--|:--|
| GLB framing | `load_glb` validates the 12-byte header, magic, version, total length, JSON chunk and optional BIN chunk, and trims the BIN payload to the declared buffer length. |
| glTF JSON | `load_json` parses scenes, nodes, meshes, primitives, materials, skins, animations, bufferViews, accessors, images and buffers; base64 `data:` buffers are decoded inline. |
| Typed accessors | `read_accessor_f32`, `read_accessor_u16` and `read_accessor_u32` honour byte offsets, byte strides, element shapes from `SCALAR` to `MAT4`, and widen integer component types. |
| Geometry | `mesh_bounds` returns the axis-aligned bounding box across every `POSITION` attribute of a mesh. |
| Materials | Metallic-roughness factors are clamped to `[0, 1]` at double precision; base colour RGBA, base colour texture index and `doubleSided` are preserved. |
| Images | `parse_data_uri` decodes base64 data URIs; `decode_image` reads raster images from a URI or a bufferView. |
| Encoding | `encode_glb` writes a parsed document back to GLB v2 with node transforms, materials, images, additional buffers as data URIs and 4-byte aligned chunks. |

## Reading an asset

```moonbit
let gltf = @moongltf.load_glb(@moongltf.sample_triangle_glb()[:])
let material = gltf.materials[0]
assert_eq(gltf.asset.version, "2.0")
assert_eq(material.name, Some("Mat0"))
assert_eq(material.pbr.metallic_factor, 0.25)
assert_eq(material.pbr.roughness_factor, 0.75)
assert_eq(gltf.skins[0].joints, [0])
assert_eq(gltf.animations[0].channels[0].target_path, "rotation")
assert_eq(gltf.animations[0].samplers[0].interpolation, "LINEAR")
```

Plain `.gltf` documents with embedded buffers work the same way; pass the BIN chunk separately when the JSON came from a GLB container:

```moonbit
let text = "{\"buffers\":[{\"byteLength\":4}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5121,\"count\":4,\"type\":\"SCALAR\"}]}"
let gltf = @moongltf.load_json(text, bin_chunk=b"\x01\x02\x03\x04")
assert_eq(@moongltf.read_accessor_u16(gltf, 0), [1, 2, 3, 4])
```

## Encoding a GLB

```moonbit
let original = @moongltf.sample_triangle_glb()
let doc = @moongltf.load_glb(original[:])
let encoded = @moongltf.encode_glb(doc)
let again = @moongltf.load_glb(encoded[:])
assert_eq(encoded.length() % 4, 0)
assert_eq(again.meshes.length(), 1)
assert_eq(@moongltf.read_accessor_u16(again, 1), [0, 1, 2])
```

## Error handling

Failures surface as the typed `GltfError` error:

| Variant | Raised when |
|:--|:--|
| `InvalidMagic(UInt32)` | A GLB does not start with the `glTF` magic. |
| `UnsupportedVersion(UInt32)` | A GLB container version is not 2. |
| `Truncated(String)` | The input ends before the declared header, chunk or container length. |
| `MalformedJson(String)` | A glTF JSON document or GLB JSON chunk is not valid JSON or UTF-8. |
| `InvalidDataUri(String)` | A data URI is missing its prefix, comma, base64 marker or valid payload. |
| `InvalidAccessor(String)` | An accessor, bufferView or buffer is out of range, too short or of an unsupported type. |
| `InvalidImage(String)` | An image has no usable payload or fails raster decoding. |

## API summary

| Package | Function | Purpose |
|:--|:--|:--|
| `moongltf` | `load_glb` | Parse a GLB v2 container into a `Gltf`. |
| `moongltf` | `load_json` | Parse glTF 2.0 JSON with an optional BIN chunk. |
| `moongltf` | `parse_data_uri` | Decode a base64 `data:` URI into media type and bytes. |
| `moongltf` | `decode_image` | Decode a raster image from an image entry. |
| `moongltf` | `read_accessor_f32` | Read an accessor as flattened `Float` components. |
| `moongltf` | `read_accessor_u16` | Read an unsigned 8/16-bit accessor as `Int32` values. |
| `moongltf` | `read_accessor_u32` | Read an unsigned 8/16/32-bit accessor as `UInt32` values. |
| `moongltf` | `mesh_bounds` | Compute the axis-aligned bounds of a mesh. |
| `moongltf` | `encode_glb` | Encode a `Gltf` document as a GLB v2 container. |
| `moongltf` | `sample_triangle_glb` | Build a self-contained sample GLB. |
| `moongltf/laws` | `law_glb_align4`, `law_glb_total_len`, `law_accessor_span`, `law_pbr_clamp`, `law_glb_header_len` | Formally proved invariants for framing, spans and clamping. |

The complete reference, with every field and type, lives at [the API page](https://moonbitstack.github.io/moongltf/api.html).

## Conformance

CI verifies all targets on `ubuntu-26.04`, `macos-26`, and `windows-2025`, and runs a parallel `conformance` job covering `moon prove src/laws` formal invariants, `scripts/gen_api.py`, `scripts/verify_gltf_ref.py`.

## License

Apache-2.0.
