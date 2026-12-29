///|
test "glb encode, decode, accessors, bounds, pbr, skin and animation" {
  let glb = @moongltf.sample_triangle_glb()
  let gltf = @moongltf.load_glb(glb[:])
  assert_eq(gltf.asset.version, "2.0")
  assert_eq(gltf.meshes.length(), 1)
  assert_eq(gltf.materials.length(), 1)
  assert_eq(gltf.skins.length(), 1)
  assert_eq(gltf.animations.length(), 1)

  let pos = @moongltf.read_accessor_f32(gltf, 0)
  assert_eq(pos.length(), 9)
  assert_eq(pos[3], 1.0)
  assert_eq(pos[7], 1.0)

  let idx = @moongltf.read_accessor_u16(gltf, 1)
  assert_eq(idx, [0, 1, 2])

  let bounds = @moongltf.mesh_bounds(gltf, 0)
  assert_eq(bounds.max.x, 1.0)
  assert_eq(bounds.max.y, 1.0)
}

///|
test "json data uri base64, invalid magic and strided accessor" {
  let gltf_json = "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"uri\":\"data:application/octet-stream;base64,AAAAAAAAAAAAAAAAAAAAAAAAgD8AAAAA\"}],\"bufferViews\":[{\"buffer\":0,\"byteOffset\":0,\"byteLength\":24,\"byteStride\":12}],\"accessors\":[{\"bufferView\":0,\"byteOffset\":0,\"componentType\":5126,\"count\":2,\"type\":\"VEC2\"}]}"
  let gltf = @moongltf.load_json(gltf_json)
  let pts = @moongltf.read_accessor_f32(gltf, 0)
  assert_eq(pts.length(), 4)
  assert_eq(pts[0], 0.0)
  assert_eq(pts[2], 0.0)
  assert_eq(pts[3], 1.0)

  let bad_glb : Bytes = b"BAD!0000000000000000"
  let mut got_invalid_magic = false
  ignore(@moongltf.load_glb(bad_glb[:])) catch {
    @moongltf.GltfError::InvalidMagic(_) => got_invalid_magic = true
    _ => ()
  }
  assert_true(got_invalid_magic)
}
