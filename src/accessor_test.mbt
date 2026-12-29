///|
fn gltf_with_bytes(
  extra_json : String,
  data : Bytes,
) -> @moongltf.Gltf raise @moongltf.GltfError {
  let uri = "data:application/octet-stream;base64," + @base64.encode(data)
  let text = "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"byteLength\":" +
    data.length().to_string() +
    ",\"uri\":\"" +
    uri +
    "\"}]," +
    extra_json +
    "}"
  @moongltf.load_json(text)
}

///|
test "read_accessor_f32 widens every accessor component type" {
  let b = Buffer()
  @fixed.write_i8(b, -1)
  @fixed.write_i8(b, 127)
  @fixed.write_u8(b, 0)
  @fixed.write_u8(b, 200)
  @fixed.write_i16(b, -300, order=@fixed.Order::Little)
  @fixed.write_i16(b, 32767, order=@fixed.Order::Little)
  @fixed.write_u16(b, 0, order=@fixed.Order::Little)
  @fixed.write_u16(b, 65535, order=@fixed.Order::Little)
  @fixed.write_u32(b, 1U, order=@fixed.Order::Little)
  @fixed.write_u32(b, 300U, order=@fixed.Order::Little)
  @fixed.write_f32(b, 0.5, order=@fixed.Order::Little)
  @fixed.write_f32(b, -2.25, order=@fixed.Order::Little)
  let data = b.to_bytes()
  assert_eq(data.length(), 28)

  let extra =
    #|"bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 28}],
    #|"accessors": [
    #|  {"bufferView": 0, "byteOffset": 0, "componentType": 5120, "count": 2, "type": "SCALAR"},
    #|  {"bufferView": 0, "byteOffset": 2, "componentType": 5121, "count": 2, "type": "SCALAR"},
    #|  {"bufferView": 0, "byteOffset": 4, "componentType": 5122, "count": 2, "type": "SCALAR"},
    #|  {"bufferView": 0, "byteOffset": 8, "componentType": 5123, "count": 2, "type": "SCALAR"},
    #|  {"bufferView": 0, "byteOffset": 12, "componentType": 5125, "count": 2, "type": "SCALAR"},
    #|  {"bufferView": 0, "byteOffset": 20, "componentType": 5126, "count": 2, "type": "SCALAR"}
    #|]
  let gltf = gltf_with_bytes(extra, data)
  assert_eq(@moongltf.read_accessor_f32(gltf, 0), [-1.0, 127.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 1), [0.0, 200.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 2), [-300.0, 32767.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 3), [0.0, 65535.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 4), [1.0, 300.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 5), [0.5, -2.25])

  assert_eq(@moongltf.read_accessor_u16(gltf, 1), [0, 200])
  assert_eq(@moongltf.read_accessor_u16(gltf, 3), [0, 65535])
  assert_eq(@moongltf.read_accessor_u32(gltf, 1), [0U, 200U])
  assert_eq(@moongltf.read_accessor_u32(gltf, 3), [0U, 65535U])
  assert_eq(@moongltf.read_accessor_u32(gltf, 4), [1U, 300U])
}

///|
test "read_accessor_u16 and u32 reject non-unsigned component types" {
  let data = b"\x01\x00\x00\x00"
  let extra =
    #|"bufferViews": [{"buffer": 0, "byteLength": 4}],
    #|"accessors": [
    #|  {"bufferView": 0, "componentType": 5120, "count": 1, "type": "SCALAR"},
    #|  {"bufferView": 0, "componentType": 5122, "count": 1, "type": "SCALAR"},
    #|  {"bufferView": 0, "componentType": 5126, "count": 1, "type": "SCALAR"},
    #|  {"bufferView": 0, "componentType": 5125, "count": 1, "type": "SCALAR"}
    #|]
  let gltf = gltf_with_bytes(extra, data)
  let mut rejected = 0
  for i in 0..<3 {
    ignore(@moongltf.read_accessor_u16(gltf, i)) catch {
      @moongltf.GltfError::InvalidAccessor(_) => rejected = rejected + 1
      _ => ()
    }
  }
  assert_eq(rejected, 3)

  let mut u32_rejected = 0
  for i in [0, 1, 2] {
    ignore(@moongltf.read_accessor_u32(gltf, i)) catch {
      @moongltf.GltfError::InvalidAccessor(_) => u32_rejected = u32_rejected + 1
      _ => ()
    }
  }
  assert_eq(u32_rejected, 3)
  ignore(@moongltf.read_accessor_u16(gltf, 3)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => u32_rejected = u32_rejected + 10
    _ => ()
  }
  assert_eq(u32_rejected, 13)
}

///|
test "typed accessors honor byte offsets, strides and matrix shapes" {
  let b = Buffer()
  for v in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0] {
    @fixed.write_f32(b, Float::from_double(v), order=@fixed.Order::Little)
  }
  let data = b.to_bytes()
  let extra =
    #|"bufferViews": [
    #|  {"buffer": 0, "byteOffset": 4, "byteLength": 32, "byteStride": 12}
    #|],
    #|"accessors": [
    #|  {"bufferView": 0, "byteOffset": 0, "componentType": 5126, "count": 2, "type": "VEC3"},
    #|  {"bufferView": 0, "byteOffset": 12, "componentType": 5126, "count": 1, "type": "VEC2"},
    #|  {"bufferView": 0, "componentType": 5126, "count": 0, "type": "VEC3"}
    #|]
  let gltf = gltf_with_bytes(extra, data)
  assert_eq(@moongltf.read_accessor_f32(gltf, 0), [1.0, 2.0, 3.0, 4.0, 5.0, 6.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 1), [4.0, 5.0])
  assert_eq(@moongltf.read_accessor_f32(gltf, 2), [])
  let bnds = @moongltf.mesh_bounds(
    @moongltf.load_json("{\"meshes\":[{\"primitives\":[]}]}"),
    0,
  )
  assert_eq(bnds.min.x, 0.0)
  assert_eq(bnds.max.x, 0.0)
  ignore(bnds)
}

///|
test "accessor validation reports out of range inputs" {
  let base = @moongltf.load_json(
    "{\"buffers\":[{\"byteLength\":8,\"uri\":\"data:application/octet-stream;base64,AAAAAAAAAAA=\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":8}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"},{\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"}]}",
  )
  let mut count = 0
  ignore(@moongltf.read_accessor_f32(base, -1)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => count = count + 1
    _ => ()
  }
  ignore(@moongltf.read_accessor_f32(base, 2)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => count = count + 1
    _ => ()
  }
  ignore(@moongltf.read_accessor_u16(base, 1)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => count = count + 1
    _ => ()
  }
  ignore(@moongltf.read_accessor_u32(base, 1)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => count = count + 1
    _ => ()
  }
  assert_eq(count, 4)

  let cases = [
    // bufferView index out of range
    "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":1,\"type\":\"SCALAR\"}]}",
    // buffer index out of range
     "{\"buffers\":[],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":1,\"type\":\"SCALAR\"}]}",
    // bufferView exceeds buffer
     "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[{\"buffer\":0,\"byteOffset\":2,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":1,\"type\":\"SCALAR\"}]}",
    // negative accessor offset
     "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"byteOffset\":-4,\"componentType\":5126,\"count\":1,\"type\":\"SCALAR\"}]}",
    // unknown accessor type
     "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":1,\"type\":\"BLOB\"}]}",
    // unknown component type
     "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":9999,\"count\":1,\"type\":\"SCALAR\"}]}",
    // byteStride smaller than the element
     "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAAAAA==\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4,\"byteStride\":8}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":2,\"type\":\"VEC3\"}]}",
    // accessor span exceeds the bufferView length
     "{\"buffers\":[{\"byteLength\":8,\"uri\":\"data:application/octet-stream;base64,AAAAAAAAAAA=\"}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"}]}",
  ]
  let mut failures = 0
  for text in cases {
    let gltf = @moongltf.load_json(text)
    ignore(@moongltf.read_accessor_f32(gltf, 0)) catch {
      @moongltf.GltfError::InvalidAccessor(_) => failures = failures + 1
      _ => ()
    }
  }
  assert_eq(failures, cases.length())

  let meshless = @moongltf.load_json("{}")
  let mut mesh_fail = false
  ignore(@moongltf.mesh_bounds(meshless, 0)) catch {
    @moongltf.GltfError::InvalidAccessor(_) => mesh_fail = true
    _ => ()
  }
  assert_eq(mesh_fail, true)
}

///|
test "mesh_bounds spans every primitive of a mesh" {
  let b = Buffer()
  for v in [-2.0, -1.0, 0.5, 4.0, 3.0, 9.0, 10.0, -5.0, 2.0] {
    @fixed.write_f32(b, Float::from_double(v), order=@fixed.Order::Little)
  }
  let extra =
    #|"bufferViews": [{"buffer": 0, "byteLength": 36}],
    #|"accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"}],
    #|"meshes": [
    #|  {"name": "TwoPrims", "primitives": [
    #|    {"attributes": {"POSITION": 0}},
    #|    {"attributes": {"NORMAL": 0}},
    #|    {"attributes": {"POSITION": 0}}
    #|  ]},
    #|  {"name": "OnePrim", "primitives": [{"attributes": {"POSITION": 0}}]}
    #|]
  let gltf = gltf_with_bytes(extra, b.to_bytes())
  let bounds = @moongltf.mesh_bounds(gltf, 0)
  assert_eq(bounds.min.x, -2.0)
  assert_eq(bounds.min.y, -5.0)
  assert_eq(bounds.min.z, 0.5)
  assert_eq(bounds.max.x, 10.0)
  assert_eq(bounds.max.y, 3.0)
  assert_eq(bounds.max.z, 9.0)
  let single = @moongltf.mesh_bounds(gltf, 1)
  assert_eq(single.min.x, -2.0)
  assert_eq(single.max.x, 10.0)
}
