# moongltf

glTF 2.0 and GLB binary asset loader and encoder with PBR materials, skins, animations, `data:` URI base64/image decoding, and typed accessors.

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

## Conformance

glTF 2.0 / GLB binary round-trip, typed accessor decoding, and `src/laws` formal invariants (`moon prove src/laws`) are verified across all 4 targets in the `conformance` CI job.
