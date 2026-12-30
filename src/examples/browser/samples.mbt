///|
let lantern_cache : Ref[Bytes?] = { val: None, }

///|
let basisu_cache : Ref[Bytes?] = { val: None, }

///|
fn append_f32(buf : Buffer, values : Array[Double]) -> Unit {
  for v in values {
    @fixed.write_f32(buf, Float::from_double(v), order=@fixed.Order::Little)
  }
}

///|
fn append_u16(buf : Buffer, values : Array[Int32]) -> Unit {
  for v in values {
    @fixed.write_u16(buf, v, order=@fixed.Order::Little)
  }
}

///|
fn bytes_of_f32(xs : Array[Double]) -> Bytes {
  let b = Buffer()
  append_f32(b, xs)
  b.to_bytes()
}

///|
fn bytes_of_u16(xs : Array[Int32]) -> Bytes {
  let b = Buffer()
  append_u16(b, xs)
  b.to_bytes()
}

///|
fn push_aligned_view(buf : Buffer, chunk : Bytes) -> (Int32, Int32) {
  while buf.length() % 4 != 0 {
    buf.write_byte(b'\x00')
  }
  let off = buf.length()
  buf.write_bytesview(chunk[:])
  (off, chunk.length())
}

///|
let lantern_vertices : Array[Double] = [
  1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.35, 0.0, 0.0, -1.35, 0.0, 0.0, 0.0, 1.0,
  0.0, 0.0, -1.0,
]

///|
let lantern_indices : Array[Int32] = [
  0, 2, 4, 4, 2, 1, 1, 2, 5, 5, 2, 0, 0, 4, 3, 3, 4, 1, 1, 5, 3, 3, 5, 0,
]

///|
fn lantern_binary() -> Bytes {
  let buf = Buffer()
  append_f32(buf, lantern_vertices)
  append_u16(buf, lantern_indices)
  append_f32(buf, [0.0, 0.5, 1.0])
  append_f32(buf, [0.0, 0.25, 0.0, 0.0, 0.4, 0.0, 0.0, 0.25, 0.0])
  append_f32(buf, [
    0.0, 0.0, 0.0, 1.0, 0.0, 0.7071067811865476, 0.0, 0.7071067811865476, 0.0, 0.0,
    0.0, 1.0,
  ])
  append_f32(buf, [
    1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0,
    1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0,
  ])
  buf.to_bytes()
}

///|
fn lantern_json_with(byte_length : Int32) -> String {
  "{\"asset\":{\"version\":\"2.0\",\"generator\":\"moongltf inspector\"}," +
  "\"scene\":0," +
  "\"scenes\":[{\"name\":\"Lantern Rig\",\"nodes\":[0]}]," +
  "\"nodes\":[" +
  "{\"name\":\"Lantern\",\"mesh\":0,\"skin\":0,\"children\":[1,2],\"translation\":[0.0,0.25,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[1.0,1.0,1.0]}," +
  "{\"name\":\"Crown\",\"translation\":[0.0,0.95,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[0.55,0.12,0.55]}," +
  "{\"name\":\"Foot\",\"translation\":[0.0,-0.9,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[0.7,0.1,0.7]}" +
  "]," +
  "\"meshes\":[{\"name\":\"LanternBody\",\"primitives\":[{\"attributes\":{\"POSITION\":0},\"indices\":1,\"material\":0,\"mode\":4}]}]," +
  "\"materials\":[" +
  "{\"name\":\"Brass\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.88,0.62,0.28,1.0],\"metallicFactor\":0.9,\"roughnessFactor\":0.32},\"doubleSided\":false}," +
  "{\"name\":\"Lacquer\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.12,0.36,0.55,1.0],\"metallicFactor\":0.05,\"roughnessFactor\":0.18},\"doubleSided\":true}" +
  "]," +
  "\"skins\":[{\"name\":\"LanternRig\",\"inverseBindMatrices\":5,\"joints\":[0,1]}]," +
  "\"animations\":[{\"name\":\"Hover\",\"channels\":[" +
  "{\"sampler\":0,\"target\":{\"node\":0,\"path\":\"translation\"}}," +
  "{\"sampler\":1,\"target\":{\"node\":1,\"path\":\"rotation\"}}" +
  "],\"samplers\":[" +
  "{\"input\":2,\"output\":3,\"interpolation\":\"LINEAR\"}," +
  "{\"input\":2,\"output\":4,\"interpolation\":\"STEP\"}" +
  "]}]," +
  "\"bufferViews\":[" +
  "{\"buffer\":0,\"byteOffset\":0,\"byteLength\":72}," +
  "{\"buffer\":0,\"byteOffset\":72,\"byteLength\":48}," +
  "{\"buffer\":0,\"byteOffset\":120,\"byteLength\":12}," +
  "{\"buffer\":0,\"byteOffset\":132,\"byteLength\":36}," +
  "{\"buffer\":0,\"byteOffset\":168,\"byteLength\":48}," +
  "{\"buffer\":0,\"byteOffset\":216,\"byteLength\":128}" +
  "]," +
  "\"accessors\":[" +
  "{\"bufferView\":0,\"componentType\":5126,\"count\":6,\"type\":\"VEC3\"}," +
  "{\"bufferView\":1,\"componentType\":5123,\"count\":24,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":2,\"componentType\":5126,\"count\":3,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":3,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"}," +
  "{\"bufferView\":4,\"componentType\":5126,\"count\":3,\"type\":\"VEC4\"}," +
  "{\"bufferView\":5,\"componentType\":5126,\"count\":2,\"type\":\"MAT4\"}" +
  "]," +
  "\"buffers\":[{\"byteLength\":" +
  byte_length.to_string() +
  "}]}"
}

///|
fn lantern_glb() -> Bytes {
  match lantern_cache.val {
    Some(bs) => bs
    None => {
      let bin = lantern_binary()
      let doc = @moongltf.load_json(
        lantern_json_with(bin.length()),
        bin_chunk=bin,
      ) catch {
        _ => return b""
      }
      let out = @moongltf.encode_glb(doc)
      lantern_cache.val = Some(out)
      out
    }
  }
}

///|
let origami_png : String = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP43+DwHwAHAAK/K9fH4gAAAABJRU5ErkJggg=="

///|
fn origami_binary() -> Bytes {
  let buf = Buffer()
  append_f32(buf, [
    0.0, 1.1, 0.0, 1.0, -0.55, 1.0, 1.0, -0.55, -1.0, -1.0, -0.55, -1.0, -1.0, -0.55,
    1.0,
  ])
  append_u16(buf, [0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 1, 1, 4, 3, 1, 3, 2])
  append_f32(buf, [0.0, 1.0])
  append_f32(buf, [0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0])
  buf.to_bytes()
}

///|
fn origami_json() -> String {
  let bin = origami_binary()
  let uri = "data:application/octet-stream;base64," + @base64.encode(bin)
  "{\"asset\":{\"version\":\"2.0\",\"generator\":\"moongltf inspector\"}," +
  "\"scene\":0,\"scenes\":[{\"name\":\"Origami\",\"nodes\":[0]}]," +
  "\"nodes\":[" +
  "{\"name\":\"Fold\",\"mesh\":0,\"children\":[1],\"translation\":[0.0,0.0,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[1.0,1.0,1.0]}," +
  "{\"name\":\"Tip\",\"translation\":[0.0,0.8,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[0.5,0.5,0.5]}" +
  "],\"meshes\":[{\"name\":\"Pyramid\",\"primitives\":[{\"attributes\":{\"POSITION\":0},\"indices\":1,\"material\":0,\"mode\":4}]}]," +
  "\"materials\":[{\"name\":\"Folded Paper\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.25,0.62,0.88,1.0],\"metallicFactor\":0.0,\"roughnessFactor\":0.82,\"baseColorTexture\":{\"index\":0}},\"doubleSided\":true}]," +
  "\"textures\":[{\"name\":\"PaperSwatch\",\"source\":0}]," +
  "\"animations\":[{\"name\":\"Tilt\",\"channels\":[{\"sampler\":0,\"target\":{\"node\":0,\"path\":\"rotation\"}}],\"samplers\":[{\"input\":2,\"output\":3,\"interpolation\":\"LINEAR\"}]}]," +
  "\"images\":[{\"name\":\"Swatch\",\"mimeType\":\"image/png\",\"uri\":\"data:image/png;base64," +
  origami_png +
  "\"}],\"bufferViews\":[" +
  "{\"buffer\":0,\"byteOffset\":0,\"byteLength\":60}," +
  "{\"buffer\":0,\"byteOffset\":60,\"byteLength\":36}," +
  "{\"buffer\":0,\"byteOffset\":96,\"byteLength\":8}," +
  "{\"buffer\":0,\"byteOffset\":104,\"byteLength\":32}" +
  "],\"accessors\":[" +
  "{\"bufferView\":0,\"componentType\":5126,\"count\":5,\"type\":\"VEC3\"}," +
  "{\"bufferView\":1,\"componentType\":5123,\"count\":18,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":2,\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":3,\"componentType\":5126,\"count\":2,\"type\":\"VEC4\"}" +
  "],\"buffers\":[{\"byteLength\":" +
  bin.length().to_string() +
  ",\"uri\":\"" +
  uri +
  "\"}]}"
}

///|
fn lamp_mip_rgba(size : Int32) -> Bytes {
  let out : FixedArray[Byte] = FixedArray::make(size * size * 4, b'\xFF')
  let tile = if size >= 8 { size / 8 } else { 1 }
  let span = size * size
  for y in 0..<size {
    for x in 0..<size {
      let cx = x * 2 - (size - 1)
      let cy = y * 2 - (size - 1)
      let r2 = cx * cx + cy * cy
      let checker = (x / tile + y / tile) % 2 == 0
      let border = x < 2 || y < 2 || x >= size - 2 || y >= size - 2
      let (r, g, b) = if border {
        (20, 57, 95)
      } else if r2 * 9 <= span {
        (250, 230, 172)
      } else if r2 * 3 <= span {
        if checker {
          (210, 98, 50)
        } else {
          (174, 72, 34)
        }
      } else if checker {
        (22, 118, 132)
      } else {
        (24, 68, 104)
      }
      let o = (y * size + x) * 4
      out[o] = r.to_byte()
      out[o + 1] = g.to_byte()
      out[o + 2] = b.to_byte()
      out[o + 3] = b'\xFF'
    }
  }
  Bytes::from_array(out)
}

///|
fn lamp_ktx2_bytes() -> Bytes {
  let m64 = @ktx2.encode_astc_image(lamp_mip_rgba(64)[:], 64, 64, 4, 4)
  let m32 = @ktx2.encode_astc_image(lamp_mip_rgba(32)[:], 32, 32, 4, 4)
  let m16 = @ktx2.encode_astc_image(lamp_mip_rgba(16)[:], 16, 16, 4, 4)
  @ktx2.encode({
    vk_format: 158,
    type_size: 1,
    width: 64,
    height: 64,
    depth: 0,
    layer_count: 0,
    face_count: 1,
    supercompression: @ktx2.Supercompression::None,
    dfd: @ktx2.build_dfd(color_model=162, transfer_function=2),
    levels: [
      { bytes: m64, uncompressed_length: m64.length(), },
      { bytes: m32, uncompressed_length: m32.length(), },
      { bytes: m16, uncompressed_length: m16.length(), },
    ],
  }) catch {
    _ => b""
  }
}

///|
fn basisu_glb() -> Bytes {
  match basisu_cache.val {
    Some(bs) => bs
    None => {
      let shade_pos = bytes_of_f32([
        0.0, 1.15, 0.0, 0.96, 0.28, 0.0, 0.48, 0.28, 0.831384, -0.48, 0.28, 0.831384,
        -0.96, 0.28, 0.0, -0.48, 0.28, -0.831384, 0.48, 0.28, -0.831384,
      ])
      let shade_idx = bytes_of_u16([
        0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4, 0, 6, 5, 0, 1, 6,
      ])
      let stand_pos = bytes_of_f32([
        0.0, 0.42, 0.0, 0.52, -0.96, 0.0, 0.0, -0.96, 0.52, -0.52, -0.96, 0.0, 0.0,
        -0.96, -0.52,
      ])
      let stand_idx = bytes_of_u16([
        0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 1, 4, 1, 2, 3, 1, 3, 4,
      ])
      let bin_buf = Buffer()
      let views = [
        push_aligned_view(bin_buf, shade_pos),
        push_aligned_view(bin_buf, shade_idx),
        push_aligned_view(bin_buf, stand_pos),
        push_aligned_view(bin_buf, stand_idx),
        push_aligned_view(bin_buf, bytes_of_f32([0.0, 0.75, 1.5])),
        push_aligned_view(
          bin_buf,
          bytes_of_f32([0.0, 0.08, 0.0, 0.0, 0.16, 0.0, 0.0, 0.08, 0.0]),
        ),
        push_aligned_view(
          bin_buf,
          @base64.decode(origami_png[:]) catch {
            _ => b""
          },
        ),
        push_aligned_view(bin_buf, lamp_ktx2_bytes()),
      ]
      let bin = bin_buf.to_bytes()
      let bvs = views
        .map(fn(p) {
          "{\"buffer\":0,\"byteOffset\":" +
          p.0.to_string() +
          ",\"byteLength\":" +
          p.1.to_string() +
          "}"
        })
        .join(",")
      let json = "{\"asset\":{\"version\":\"2.0\",\"generator\":\"moongltf inspector\"}," +
        "\"extensionsUsed\":[\"KHR_texture_basisu\"],\"scene\":0," +
        "\"scenes\":[{\"name\":\"Basisu Lamp\",\"nodes\":[0]}]," +
        "\"nodes\":[" +
        "{\"name\":\"LampShade\",\"mesh\":0,\"children\":[1],\"translation\":[0.0,0.08,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[1.0,1.0,1.0]}," +
        "{\"name\":\"LampStand\",\"mesh\":1,\"translation\":[0.0,0.0,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[1.0,1.0,1.0]}" +
        "],\"meshes\":[" +
        "{\"name\":\"CopperShade\",\"primitives\":[{\"attributes\":{\"POSITION\":0},\"indices\":1,\"material\":0,\"mode\":4}]}," +
        "{\"name\":\"BrassPedestal\",\"primitives\":[{\"attributes\":{\"POSITION\":2},\"indices\":3,\"material\":1,\"mode\":4}]}" +
        "],\"materials\":[" +
        "{\"name\":\"Copper Shade\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.86,0.48,0.26,1.0],\"metallicFactor\":0.68,\"roughnessFactor\":0.36,\"baseColorTexture\":{\"index\":0}},\"doubleSided\":true}," +
        "{\"name\":\"Brass Stand\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.78,0.64,0.34,1.0],\"metallicFactor\":0.88,\"roughnessFactor\":0.28},\"doubleSided\":false}" +
        "],\"textures\":[{\"name\":\"LampAlbedo\",\"source\":0,\"extensions\":{\"KHR_texture_basisu\":{\"source\":1}}}]," +
        "\"images\":[" +
        "{\"name\":\"FallbackPng\",\"mimeType\":\"image/png\",\"bufferView\":6}," +
        "{\"name\":\"CopperShadeKtx2\",\"mimeType\":\"image/ktx2\",\"bufferView\":7}" +
        "],\"animations\":[{\"name\":\"Float\",\"channels\":[{\"sampler\":0,\"target\":{\"node\":0,\"path\":\"translation\"}}],\"samplers\":[{\"input\":4,\"output\":5,\"interpolation\":\"LINEAR\"}]}]," +
        "\"bufferViews\":[" +
        bvs +
        "],\"accessors\":[" +
        "{\"bufferView\":0,\"componentType\":5126,\"count\":7,\"type\":\"VEC3\"}," +
        "{\"bufferView\":1,\"componentType\":5123,\"count\":18,\"type\":\"SCALAR\"}," +
        "{\"bufferView\":2,\"componentType\":5126,\"count\":5,\"type\":\"VEC3\"}," +
        "{\"bufferView\":3,\"componentType\":5123,\"count\":18,\"type\":\"SCALAR\"}," +
        "{\"bufferView\":4,\"componentType\":5126,\"count\":3,\"type\":\"SCALAR\"}," +
        "{\"bufferView\":5,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"}" +
        "],\"buffers\":[{\"byteLength\":" +
        bin.length().to_string() +
        "}]}"
      let doc = @moongltf.load_json(json, bin_chunk=bin) catch {
        _ => return b""
      }
      let out = @moongltf.encode_glb(doc)
      basisu_cache.val = Some(out)
      out
    }
  }
}
