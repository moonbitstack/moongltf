---
name: moongltf
description: Load and encode glTF 2.0 JSON and GLB v2 binary 3D assets, PBR materials, skins, animations and typed accessors in MoonBit.
---

# moongltf

Use `@moongltf` to parse glTF 2.0 JSON or GLB v2 binary containers and read typed vertex/index accessors.

```moonbit
test "skill_glb_roundtrip" {
  let glb = @moongltf.sample_triangle_glb()
  let doc = @moongltf.load_glb(glb[:])
  let re_glb = @moongltf.encode_glb(doc)
  let doc2 = @moongltf.load_glb(re_glb[:])
  assert_eq(doc2.meshes.length(), 1)
  assert_eq(@moongltf.read_accessor_u16(doc2, 1), [0, 1, 2])
}
```
