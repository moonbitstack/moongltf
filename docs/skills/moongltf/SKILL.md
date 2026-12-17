---
name: moongltf
description: "Load, inspect and encode glTF 2.0 JSON and GLB v2 binary 3D assets in MoonBit: scenes, nodes, meshes, PBR materials, skins, animations, typed accessors and raster images."
---

# moongltf

Use `@moongltf` when a MoonBit program needs to read glTF 2.0 JSON or GLB v2
binary containers, inspect their scene graph and buffers, or write a document
back as a self-contained GLB. The library parses bytes; it does not upload to
a GPU or solve skeletal animation blending.

## Install and import

```bash
moon add moonbitstack/moongltf
```

```text
import {
  "moonbitstack/moongltf",
}
```

## Common tasks

### Load a GLB and inspect its scene

`load_glb` validates the header, JSON chunk and BIN chunk. Values missing from
the document keep their glTF defaults. Every failure is a typed `GltfError`.

```moonbit
test "skill_load_glb" {
  let glb = @moongltf.sample_triangle_glb()
  let gltf = @moongltf.load_glb(glb[:])
  assert_eq(gltf.asset.version, "2.0")
  assert_eq(gltf.meshes[0].primitives[0].attributes.get("POSITION"), Some(0))
  assert_eq(gltf.materials[0].pbr.roughness_factor, 0.75)
  assert_eq(gltf.animations[0].channels[0].target_path, "rotation")
}
```

### Read vertex and index data

Accessors are flattened element by element. Pass the accessor index, not the
bufferView index. `read_accessor_f32` widens integer component types;
`read_accessor_u16` and `read_accessor_u32` accept only unsigned accessors and
raise `InvalidAccessor` otherwise.

```moonbit
test "skill_read_accessors" {
  let gltf = @moongltf.load_glb(@moongltf.sample_triangle_glb()[:])
  let positions = @moongltf.read_accessor_f32(gltf, 0)
  let indices = @moongltf.read_accessor_u16(gltf, 1)
  let bounds = @moongltf.mesh_bounds(gltf, 0)
  assert_eq(positions.length(), 9)
  assert_eq(indices, [0, 1, 2])
  assert_eq(bounds.max.x, 1.0)
}
```

### Parse a JSON document with embedded buffers

`load_json` decodes base64 `data:` URIs into `gltf.buffers`. If the JSON came
out of a GLB, pass the BIN chunk with `bin_chunk=`; it backs buffer zero.

```moonbit
test "skill_load_json" {
  let text = "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"byteLength\":4}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5121,\"count\":4,\"type\":\"SCALAR\"}]}"
  let gltf = @moongltf.load_json(text, bin_chunk=b"\x02\x04\x06\x08")
  assert_eq(@moongltf.read_accessor_u32(gltf, 0), [2U, 4U, 6U, 8U])
}
```

### Encode a GLB

`encode_glb` preserves node transforms, materials, base colour textures,
images and extra buffers, pads both chunks to four bytes and trims trailing
buffer padding on the next load.

```moonbit
test "skill_glb_roundtrip" {
  let glb = @moongltf.sample_triangle_glb()
  let doc = @moongltf.load_glb(glb[:])
  let re_glb = @moongltf.encode_glb(doc)
  let doc2 = @moongltf.load_glb(re_glb[:])
  assert_eq(re_glb.length() % 4, 0)
  assert_eq(doc2.meshes.length(), 1)
  assert_eq(@moongltf.read_accessor_u16(doc2, 1), [0, 1, 2])
}
```

## Rules that prevent surprises

- Accessor indices are not bufferView indices; `read_accessor_*` takes the
  accessor index from `attributes` or `indices`.
- `read_accessor_u16` accepts `UNSIGNED_BYTE` and `UNSIGNED_SHORT` accessors;
  `read_accessor_u32` accepts unsigned byte, short and int accessors. Other
  component types raise `InvalidAccessor`.
- `byteStride` comes from the bufferView; the element size comes from the
  accessor type and component type. Both must fit inside the bufferView.
- `mesh_bounds` returns `(0, 0, 0)` to `(0, 0, 0)` for a mesh with no
  `POSITION` attribute.
- `decode_image` only reads inline `data:` URIs or bufferViews. External file
  URIs raise `InvalidImage`.
- Metallic and roughness factors are clamped to `[0, 1]`; base colour factors
  are kept as doubles.
