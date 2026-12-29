///|
let tiny_png_base64 : String = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP43+DwHwAHAAK/K9fH4gAAAABJRU5ErkJggg=="

///|
test "parse_data_uri accepts base64 payloads and reports mime type" {
  let (mime, data) = @moongltf.parse_data_uri(
    "data:application/octet-stream;base64,AAECAw==",
  )
  assert_eq(mime, "application/octet-stream")
  assert_eq(data.length(), 4)
  assert_eq(data[0], b'\x00')
  assert_eq(data[1], b'\x01')
  assert_eq(data[2], b'\x02')
  assert_eq(data[3], b'\x03')

  let (empty_mime, single) = @moongltf.parse_data_uri("data:;base64,AA==")
  assert_eq(empty_mime, "")
  assert_eq(single.length(), 1)
  assert_eq(single[0], b'\x00')
}

///|
test "parse_data_uri rejects malformed data uris" {
  let mut seen = ""
  ignore(@moongltf.parse_data_uri("plain-text")) catch {
    @moongltf.GltfError::InvalidDataUri(_) => seen = "prefix"
    _ => ()
  }
  assert_eq(seen, "prefix")

  seen = ""
  ignore(@moongltf.parse_data_uri("data:text/plain;base64")) catch {
    @moongltf.GltfError::InvalidDataUri(_) => seen = "comma"
    _ => ()
  }
  assert_eq(seen, "comma")

  seen = ""
  ignore(@moongltf.parse_data_uri("data:text/plain,hello")) catch {
    @moongltf.GltfError::InvalidDataUri(_) => seen = "base64"
    _ => ()
  }
  assert_eq(seen, "base64")

  seen = ""
  ignore(@moongltf.parse_data_uri("data:text/plain;base64,@@@")) catch {
    @moongltf.GltfError::InvalidDataUri(_) => seen = "payload"
    _ => ()
  }
  assert_eq(seen, "payload")
}

///|
test "load_json parses the full document structure" {
  let text =
    #|{
    #|  "asset": {"version": "2.0", "generator": "unit-test"},
    #|  "scene": 1,
    #|  "scenes": [{"name": "First", "nodes": [0]}, {"nodes": [1, 2]}],
    #|  "nodes": [
    #|    {"name": "Root", "mesh": 0, "skin": 0, "children": [1],
    #|     "translation": [1.0, 2.0, 3.0],
    #|     "rotation": [0.0, 0.0, 0.0, 1.0],
    #|     "scale": [2.0, 2.0, 2.0]},
    #|    {"name": "Child"},
    #|    {"mesh": 0, "skin": 1}
    #|  ],
    #|  "meshes": [{"name": "Quad", "primitives": [
    #|    {"attributes": {"POSITION": 0, "TEXCOORD_0": 1},
    #|     "indices": 2, "material": 0, "mode": 4},
    #|    {"attributes": {"POSITION": 0}, "mode": 0}
    #|  ]}],
    #|  "materials": [
    #|    {"name": "Paint", "pbrMetallicRoughness": {
    #|      "baseColorFactor": [0.8, 0.6, 0.4, 1.0],
    #|      "metallicFactor": 0.3, "roughnessFactor": 0.7,
    #|      "baseColorTexture": {"index": 0}}, "doubleSided": true},
    #|    {"pbrMetallicRoughness": {"metallicFactor": -2.0, "roughnessFactor": 5.0}},
    #|    {"name": "Default"}
    #|  ],
    #|  "skins": [{"name": "Rig", "joints": [1, 2], "inverseBindMatrices": 3}],
    #|  "animations": [{"name": "Wave",
    #|    "channels": [
    #|      {"sampler": 0, "target": {"node": 1, "path": "translation"}},
    #|      {"sampler": 1}
    #|    ],
    #|    "samplers": [
    #|      {"input": 0, "output": 1, "interpolation": "STEP"},
    #|      {"input": 0, "output": 1}
    #|    ]}],
    #|  "bufferViews": [
    #|    {"buffer": 0, "byteOffset": 0, "byteLength": 16},
    #|    {"buffer": 1, "byteOffset": 0, "byteLength": 12},
    #|    {"buffer": 2, "byteOffset": 0, "byteLength": 12},
    #|    {"buffer": 2, "byteOffset": 0, "byteLength": 6, "byteStride": 2}
    #|  ],
    #|  "accessors": [
    #|    {"bufferView": 0, "componentType": 5126, "count": 2, "type": "VEC2"},
    #|    {"bufferView": 1, "componentType": 5125, "count": 3, "type": "SCALAR"},
    #|    {"bufferView": 2, "componentType": 5125, "count": 3, "type": "SCALAR"},
    #|    {"bufferView": 3, "componentType": 5123, "count": 3, "type": "SCALAR"}
    #|  ],
    #|  "images": [
    #|    {"name": "Embedded", "uri": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP43+DwHwAHAAK/K9fH4gAAAABJRU5ErkJggg==", "mimeType": "image/png"},
    #|    {"name": "FromView", "mimeType": "image/png", "bufferView": 2}
    #|  ],
    #|  "buffers": [
    #|    {"byteLength": 16, "uri": "data:application/octet-stream;base64,AAAAAAAAAD8AAIA/AADAPw=="},
    #|    {"byteLength": 12, "uri": "data:application/octet-stream;base64,CgAAABQAAAAeAAAA"},
    #|    {"byteLength": 12, "uri": "data:application/octet-stream;base64,AQAAAAIAAAADAAAA"}
    #|  ]
    #|}
  let gltf = @moongltf.load_json(text)
  assert_eq(gltf.asset.version, "2.0")
  assert_eq(gltf.asset.generator, Some("unit-test"))
  assert_eq(gltf.scene, Some(1))
  assert_eq(gltf.scenes.length(), 2)
  assert_eq(gltf.scenes[0].name, Some("First"))
  assert_eq(gltf.scenes[0].nodes, [0])
  assert_eq(gltf.scenes[1].name, None)
  assert_eq(gltf.scenes[1].nodes, [1, 2])

  assert_eq(gltf.nodes.length(), 3)
  let root = gltf.nodes[0]
  assert_eq(root.name, Some("Root"))
  assert_eq(root.mesh, Some(0))
  assert_eq(root.skin, Some(0))
  assert_eq(root.children, [1])
  assert_eq(root.translation, [1.0, 2.0, 3.0])
  assert_eq(root.rotation, [0.0, 0.0, 0.0, 1.0])
  assert_eq(root.scale, [2.0, 2.0, 2.0])
  let child = gltf.nodes[1]
  assert_eq(child.mesh, None)
  assert_eq(child.skin, None)
  assert_eq(child.children, [])
  assert_eq(child.translation, [0.0, 0.0, 0.0])
  assert_eq(child.rotation, [0.0, 0.0, 0.0, 1.0])
  assert_eq(child.scale, [1.0, 1.0, 1.0])
  assert_eq(gltf.nodes[2].name, None)
  assert_eq(gltf.nodes[2].skin, Some(1))

  assert_eq(gltf.meshes.length(), 1)
  assert_eq(gltf.meshes[0].name, Some("Quad"))
  assert_eq(gltf.meshes[0].primitives.length(), 2)
  let prim = gltf.meshes[0].primitives[0]
  assert_eq(prim.attributes.get("POSITION"), Some(0))
  assert_eq(prim.attributes.get("TEXCOORD_0"), Some(1))
  assert_eq(prim.indices, Some(2))
  assert_eq(prim.material, Some(0))
  assert_eq(prim.mode, 4)
  let prim2 = gltf.meshes[0].primitives[1]
  assert_eq(prim2.indices, None)
  assert_eq(prim2.material, None)
  assert_eq(prim2.mode, 0)

  assert_eq(gltf.materials.length(), 3)
  let paint = gltf.materials[0]
  assert_eq(paint.name, Some("Paint"))
  assert_eq(paint.pbr.base_color_factor, [0.8, 0.6, 0.4, 1.0])
  assert_eq(paint.pbr.metallic_factor, 0.3)
  assert_eq(paint.pbr.roughness_factor, 0.7)
  assert_eq(paint.pbr.base_color_texture, Some(0))
  assert_eq(paint.double_sided, true)
  let clamped = gltf.materials[1].pbr
  assert_eq(clamped.metallic_factor, 0.0)
  assert_eq(clamped.roughness_factor, 1.0)
  assert_eq(clamped.base_color_factor, [1.0, 1.0, 1.0, 1.0])
  assert_eq(clamped.base_color_texture, None)
  let default_mat = gltf.materials[2]
  assert_eq(default_mat.name, Some("Default"))
  assert_eq(default_mat.double_sided, false)
  assert_eq(default_mat.pbr.metallic_factor, 1.0)
  assert_eq(default_mat.pbr.roughness_factor, 1.0)

  assert_eq(gltf.skins.length(), 1)
  assert_eq(gltf.skins[0].name, Some("Rig"))
  assert_eq(gltf.skins[0].joints, [1, 2])
  assert_eq(gltf.skins[0].inverse_bind_matrices, Some(3))

  assert_eq(gltf.animations.length(), 1)
  let clip = gltf.animations[0]
  assert_eq(clip.name, Some("Wave"))
  assert_eq(clip.channels.length(), 2)
  assert_eq(clip.channels[0].sampler, 0)
  assert_eq(clip.channels[0].target_node, Some(1))
  assert_eq(clip.channels[0].target_path, "translation")
  assert_eq(clip.channels[1].sampler, 1)
  assert_eq(clip.channels[1].target_node, None)
  assert_eq(clip.channels[1].target_path, "translation")
  assert_eq(clip.samplers.length(), 2)
  assert_eq(clip.samplers[0].interpolation, "STEP")
  assert_eq(clip.samplers[0].input, 0)
  assert_eq(clip.samplers[0].output, 1)
  assert_eq(clip.samplers[1].interpolation, "LINEAR")

  assert_eq(gltf.buffer_views.length(), 4)
  assert_eq(gltf.buffer_views[3].byte_stride, Some(2))
  let acc = gltf.accessors[0]
  assert_eq(acc.buffer_view, Some(0))
  assert_eq(acc.byte_offset, 0)
  assert_eq(acc.component_type, 5126)
  assert_eq(acc.count, 2)
  assert_eq(acc.accessor_type, "VEC2")
  let acc_arr = gltf.accessors[3]
  assert_eq(acc_arr.component_type, 5123)

  assert_eq(gltf.images.length(), 2)
  assert_eq(gltf.images[0].name, Some("Embedded"))
  assert_eq(gltf.images[0].mime_type, Some("image/png"))
  assert_eq(gltf.images[0].buffer_view, None)
  assert_eq(gltf.images[1].name, Some("FromView"))
  assert_eq(gltf.images[1].uri, None)
  assert_eq(gltf.images[1].buffer_view, Some(2))

  assert_eq(gltf.buffers.length(), 3)
  assert_eq(gltf.buffers[0].length(), 16)
  assert_eq(gltf.buffers[1].length(), 12)
  assert_eq(gltf.buffers[2].length(), 12)

  let tex = @moongltf.read_accessor_f32(gltf, 0)
  assert_eq(tex, [0.0, 0.5, 1.0, 1.5])
  let idx = @moongltf.read_accessor_u32(gltf, 1)
  assert_eq(idx, [10U, 20U, 30U])
  let idx_from_view = @moongltf.read_accessor_u32(gltf, 2)
  assert_eq(idx_from_view, [1U, 2U, 3U])
  let small = @moongltf.read_accessor_u16(gltf, 3)
  assert_eq(small, [1, 0, 2])
}

///|
test "load_json applies defaults and accepts a binary chunk" {
  let minimal = @moongltf.load_json("{}")
  assert_eq(minimal.asset.version, "2.0")
  assert_eq(minimal.asset.generator, None)
  assert_eq(minimal.scene, None)
  assert_eq(minimal.scenes.length(), 0)
  assert_eq(minimal.buffers.length(), 0)

  let with_bin =
    #|{
    #|  "asset": {"version": "2.0"},
    #|  "buffers": [{"byteLength": 4}, {"byteLength": 4}],
    #|  "bufferViews": [{"buffer": 0, "byteLength": 4}],
    #|  "accessors": [{"bufferView": 0, "componentType": 5121, "count": 4, "type": "SCALAR"}]
    #|}
  let gltf = @moongltf.load_json(with_bin, bin_chunk=b"\x07\x08\x09\x0a")
  assert_eq(gltf.buffers.length(), 2)
  assert_eq(gltf.buffers[0].length(), 4)
  assert_eq(gltf.buffers[0][3], b'\x0a')
  assert_eq(gltf.buffers[1].length(), 0)
  assert_eq(@moongltf.read_accessor_u16(gltf, 0), [7, 8, 9, 10])
  assert_eq(@moongltf.read_accessor_u32(gltf, 0), [7U, 8U, 9U, 10U])
  assert_eq(@moongltf.read_accessor_f32(gltf, 0), [7.0, 8.0, 9.0, 10.0])
}

///|
test "load_json rejects malformed json and bad buffer data uris" {
  let mut kind = ""
  ignore(@moongltf.load_json("{not json")) catch {
    @moongltf.GltfError::MalformedJson(_) => kind = "json"
    _ => ()
  }
  assert_eq(kind, "json")

  kind = ""
  ignore(
    @moongltf.load_json(
      "{\"buffers\":[{\"byteLength\":1,\"uri\":\"data:text/plain,abc\"}]}",
    ),
  ) catch {
    @moongltf.GltfError::InvalidDataUri(_) => kind = "uri"
    _ => ()
  }
  assert_eq(kind, "uri")
}

///|
test "decode_image reads a raster from a data uri and from a bufferView" {
  let from_uri = "{\"images\":[{\"uri\":\"data:image/png;base64," +
    tiny_png_base64 +
    "\"}]}"
  let gltf = @moongltf.load_json(from_uri)
  let img = @moongltf.decode_image(gltf, 0)
  assert_eq(img.width, 1)
  assert_eq(img.height, 1)

  let from_view = "{\"images\":[{\"mimeType\":\"image/png\",\"bufferView\":0}]," +
    "\"bufferViews\":[{\"buffer\":0,\"byteOffset\":0,\"byteLength\":70}]," +
    "\"buffers\":[{\"byteLength\":70,\"uri\":\"data:image/png;base64," +
    tiny_png_base64 +
    "\"}]}"
  let gltf2 = @moongltf.load_json(from_view)
  let img2 = @moongltf.decode_image(gltf2, 0)
  assert_eq(img2.width, 1)
  assert_eq(img2.height, 1)
}

///|
test "decode_image reports missing, out of range and invalid images" {
  let gltf = @moongltf.load_json(
    "{\"images\":[{\"uri\":\"data:image/png;base64,AAAA\"},{\"bufferView\":0}],\"bufferViews\":[{\"buffer\":0,\"byteOffset\":4,\"byteLength\":4}],\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AAECAw==\"}]}",
  )
  let mut kind = ""
  ignore(@moongltf.decode_image(gltf, 2)) catch {
    @moongltf.GltfError::InvalidImage(_) => kind = "range"
    _ => ()
  }
  assert_eq(kind, "range")

  kind = ""
  ignore(@moongltf.decode_image(gltf, 0)) catch {
    @moongltf.GltfError::InvalidImage(_) => kind = "raster"
    _ => ()
  }
  assert_eq(kind, "raster")

  kind = ""
  ignore(@moongltf.decode_image(gltf, 1)) catch {
    @moongltf.GltfError::InvalidImage(_) => kind = "bounds"
    _ => ()
  }
  assert_eq(kind, "bounds")

  let no_payload = @moongltf.load_json("{\"images\":[{}]}")
  kind = ""
  ignore(@moongltf.decode_image(no_payload, 0)) catch {
    @moongltf.GltfError::InvalidImage(_) => kind = "empty"
    _ => ()
  }
  assert_eq(kind, "empty")
}

///|
fn make_glb(json_text : String, bin : Bytes?) -> Bytes {
  let json_raw = @utf8.encode(json_text)
  let json_pad = (4 - json_raw.length() % 4) % 4
  let json_len = json_raw.length() + json_pad
  let bin_len = match bin {
    Some(b) => b.length() + (4 - b.length() % 4) % 4
    None => 0
  }
  let total = 12 +
    8 +
    json_len +
    (match bin {
      Some(_) => 8 + bin_len
      None => 0
    })
  let out = Buffer()
  @fixed.write_u32(out, 0x46546C67U, order=@fixed.Order::Little)
  @fixed.write_u32(out, 2U, order=@fixed.Order::Little)
  @fixed.write_u32(out, total.reinterpret_as_uint(), order=@fixed.Order::Little)
  @fixed.write_u32(
    out,
    json_len.reinterpret_as_uint(),
    order=@fixed.Order::Little,
  )
  @fixed.write_u32(out, 0x4E4F534AU, order=@fixed.Order::Little)
  out.write_bytesview(json_raw[:])
  for _i = 0; _i < json_pad; _i = _i + 1 {
    out.write_byte(b'\x20')
  }
  match bin {
    Some(b) => {
      @fixed.write_u32(
        out,
        bin_len.reinterpret_as_uint(),
        order=@fixed.Order::Little,
      )
      @fixed.write_u32(out, 0x004E4942U, order=@fixed.Order::Little)
      out.write_bytesview(b[:])
      for _i = 0; _i < bin_len - b.length(); _i = _i + 1 {
        out.write_byte(b'\x00')
      }
    }
    None => ()
  }
  out.to_bytes()
}

///|
test "load_glb reads json and bin chunks and applies defaults" {
  let glb = make_glb(
    "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"byteLength\":4}],\"bufferViews\":[{\"buffer\":0,\"byteLength\":4}],\"accessors\":[{\"bufferView\":0,\"componentType\":5121,\"count\":4,\"type\":\"SCALAR\"}]}",
    Some(b"\x01\x02\x03\x04"),
  )
  let gltf = @moongltf.load_glb(glb[:])
  assert_eq(gltf.asset.version, "2.0")
  assert_eq(gltf.buffers[0].length(), 4)
  assert_eq(@moongltf.read_accessor_u16(gltf, 0), [1, 2, 3, 4])

  let json_only = make_glb("{\"asset\":{\"version\":\"2.0\"}}", None)
  let gltf2 = @moongltf.load_glb(json_only[:])
  assert_eq(gltf2.buffers.length(), 0)

  let data_uri_inside_glb = @moongltf.load_glb(
    make_glb(
      "{\"buffers\":[{\"byteLength\":4,\"uri\":\"data:application/octet-stream;base64,AQIDBA==\"}]}",
      None,
    )[:],
  )
  assert_eq(data_uri_inside_glb.buffers[0].length(), 4)
  assert_eq(data_uri_inside_glb.buffers[0][0], b'\x01')
}

///|
test "load_glb rejects bad framing and reports the reason" {
  let mut kind = ""
  ignore(@moongltf.load_glb(b"short"[:])) catch {
    @moongltf.GltfError::Truncated(_) => kind = "short"
    _ => ()
  }
  assert_eq(kind, "short")

  let bad_json = make_glb("{oops", None)
  kind = ""
  ignore(@moongltf.load_glb(bad_json[:])) catch {
    @moongltf.GltfError::MalformedJson(_) => kind = "json"
    _ => ()
  }
  assert_eq(kind, "json")

  let good = make_glb(
    "{\"asset\":{\"version\":\"2.0\"}}",
    Some(b"\x01\x02\x03\x04"),
  )
  let w = Buffer()
  w.write_bytesview(good[0:4][:])
  @fixed.write_u32(w, 3U, order=@fixed.Order::Little)
  w.write_bytesview(good[8:][:])
  let mut version_kind = ""
  ignore(@moongltf.load_glb(w.to_bytes()[:])) catch {
    @moongltf.GltfError::UnsupportedVersion(v) => version_kind = "v\{v}"
    _ => ()
  }
  assert_eq(version_kind, "v3")

  // Total length claims more bytes than the input carries.
  let patched = Buffer()
  patched.write_bytesview(good[0:8][:])
  @fixed.write_u32(
    patched,
    (good.length() + 8).reinterpret_as_uint(),
    order=@fixed.Order::Little,
  )
  patched.write_bytesview(good[12:][:])
  let over = patched.to_bytes()
  kind = ""
  ignore(@moongltf.load_glb(over[:])) catch {
    @moongltf.GltfError::Truncated(_) => kind = "total"
    _ => ()
  }
  assert_eq(kind, "total")

  // The first chunk is not a JSON chunk.
  let wrong_chunk = Buffer()
  wrong_chunk.write_bytesview(good[0:16][:])
  @fixed.write_u32(wrong_chunk, 0x004E4942U, order=@fixed.Order::Little)
  wrong_chunk.write_bytesview(good[20:][:])
  kind = ""
  ignore(@moongltf.load_glb(wrong_chunk.to_bytes()[:])) catch {
    @moongltf.GltfError::Truncated(_) => kind = "chunk"
    _ => ()
  }
  assert_eq(kind, "chunk")

  // JSON chunk length runs past the declared container length.
  let overflow_chunk = Buffer()
  overflow_chunk.write_bytesview(good[0:12][:])
  @fixed.write_u32(overflow_chunk, 1000U, order=@fixed.Order::Little)
  overflow_chunk.write_bytesview(good[16:][:])
  kind = ""
  ignore(@moongltf.load_glb(overflow_chunk.to_bytes()[:])) catch {
    @moongltf.GltfError::Truncated(_) => kind = "overflow"
    _ => ()
  }
  assert_eq(kind, "overflow")

  // BIN chunk length runs past the declared container length.
  let bin_over = Buffer()
  @fixed.write_u32(bin_over, 0x46546C67U, order=@fixed.Order::Little)
  @fixed.write_u32(bin_over, 2U, order=@fixed.Order::Little)
  @fixed.write_u32(bin_over, 32U, order=@fixed.Order::Little)
  @fixed.write_u32(bin_over, 4U, order=@fixed.Order::Little)
  @fixed.write_u32(bin_over, 0x4E4F534AU, order=@fixed.Order::Little)
  bin_over.write_bytesview(b"{}  "[:])
  @fixed.write_u32(bin_over, 100U, order=@fixed.Order::Little)
  @fixed.write_u32(bin_over, 0x004E4942U, order=@fixed.Order::Little)
  kind = ""
  ignore(@moongltf.load_glb(bin_over.to_bytes()[:])) catch {
    @moongltf.GltfError::Truncated(_) => kind = "bin"
    _ => ()
  }
  assert_eq(kind, "bin")

  // Invalid UTF-8 in the JSON chunk is reported as malformed JSON.
  let bad_utf8 = Buffer()
  @fixed.write_u32(bad_utf8, 0x46546C67U, order=@fixed.Order::Little)
  @fixed.write_u32(bad_utf8, 2U, order=@fixed.Order::Little)
  @fixed.write_u32(bad_utf8, 24U, order=@fixed.Order::Little)
  @fixed.write_u32(bad_utf8, 4U, order=@fixed.Order::Little)
  @fixed.write_u32(bad_utf8, 0x4E4F534AU, order=@fixed.Order::Little)
  bad_utf8.write_byte(b'\xff')
  bad_utf8.write_byte(b'\xfe')
  bad_utf8.write_byte(b' ')
  bad_utf8.write_byte(b' ')
  kind = ""
  ignore(@moongltf.load_glb(bad_utf8.to_bytes()[:])) catch {
    @moongltf.GltfError::MalformedJson(_) => kind = "utf8"
    _ => ()
  }
  assert_eq(kind, "utf8")
}
