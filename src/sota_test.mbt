///|
struct MapResolver {
  files : Map[String, Bytes]
}

///|
impl @moongltf.BufferResolver for MapResolver with fn resolve_bytes(self, uri) {
  match self.files.get(uri) {
    Some(b) => b
    None => raise @moongltf.GltfError::IoError("missing uri: " + uri)
  }
}

///|
struct TagCodec {
  ext_name : String
}

///|
impl @moongltf.ExtensionCodec for TagCodec with fn name(self) {
  self.ext_name
}

///|
impl @moongltf.ExtensionCodec for TagCodec with fn decode(_self, v) {
  v
}

///|
test "limits resolve, error classification and path sandbox" {
  let lim = @moongltf.Limits::resolve(max_buffer_bytes=16L)
  assert_eq(lim.max_buffer_bytes, 16L)
  assert_eq(
    @moongltf.GltfError::Exceeded("x").error_class(),
    @moonward.ErrorClass::Exceeded,
  )
  assert_eq(
    @moongltf.GltfError::IoError("x").error_class(),
    @moonward.ErrorClass::Broken,
  )
  assert_eq(
    @moongltf.GltfError::UnsupportedExtension("EXT_foo").error_class(),
    @moonward.ErrorClass::Refused,
  )
  let mut denied = false
  ignore(@moongltf.check_safe_uri("../../etc/passwd")) catch {
    @moongltf.GltfError::PathDenied(_) => denied = true
    _ => ()
  }
  assert_true(denied)

  let mut budget_hit = false
  ignore(lim.check_buffer_budget(10L, 10L)) catch {
    @moongltf.GltfError::Exceeded(_) => budget_hit = true
    _ => ()
  }
  assert_true(budget_hit)
}

///|
test "extensionsRequired gate, custom ExtensionCodec and node cycle detection" {
  let bad = "{\"asset\":{\"version\":\"2.0\"},\"extensionsRequired\":[\"EXT_unknown\"]}"
  let mut rejected = false
  ignore(@moongltf.load_json(bad)) catch {
    @moongltf.GltfError::UnsupportedExtension(n) =>
      rejected = n == "EXT_unknown"
    _ => ()
  }
  assert_true(rejected)

  let codec : TagCodec = { ext_name: "EXT_unknown", }
  let ok = @moongltf.load_json(bad, codecs=[codec])
  assert_eq(ok.extensions_required, ["EXT_unknown"])

  let cycle = "{\"asset\":{\"version\":\"2.0\"},\"nodes\":[{\"children\":[1]},{\"children\":[0]}]}"
  let mut got_cycle = false
  ignore(@moongltf.load_json(cycle)) catch {
    @moongltf.GltfError::InvalidAsset(_) => got_cycle = true
    _ => ()
  }
  assert_true(got_cycle)
}

///|
test "sparse accessor, quantization dequantization and typed readers" {
  let base_buf = Buffer()
  // 3 base VEC3 floats = 36B
  for _i = 0; _i < 9; _i = _i + 1 {
    @fixed.write_f32(base_buf, 0.0, order=@fixed.Order::Little)
  }
  // sparse index: u16 [1] (2B + 2B pad)
  @fixed.write_u16(base_buf, 1, order=@fixed.Order::Little)
  @fixed.write_u16(base_buf, 0, order=@fixed.Order::Little)
  // sparse value: [1.0, 2.0, 3.0] (12B)
  @fixed.write_f32(base_buf, 1.0, order=@fixed.Order::Little)
  @fixed.write_f32(base_buf, 2.0, order=@fixed.Order::Little)
  @fixed.write_f32(base_buf, 3.0, order=@fixed.Order::Little)
  // quantized i16 snorm: [-32767, 0, 32767] (6B)
  @fixed.write_i16(base_buf, -32767, order=@fixed.Order::Little)
  @fixed.write_i16(base_buf, 0, order=@fixed.Order::Little)
  @fixed.write_i16(base_buf, 32767, order=@fixed.Order::Little)
  let raw = base_buf.to_bytes()
  let uri = "data:application/octet-stream;base64," + @base64.encode(raw)
  let text = "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"byteLength\":" +
    raw.length().to_string() +
    ",\"uri\":\"" +
    uri +
    "\"}],\"bufferViews\":[{\"buffer\":0,\"byteOffset\":0,\"byteLength\":36},{\"buffer\":0,\"byteOffset\":36,\"byteLength\":2},{\"buffer\":0,\"byteOffset\":40,\"byteLength\":12},{\"buffer\":0,\"byteOffset\":52,\"byteLength\":6}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\",\"sparse\":{\"count\":1,\"indices\":{\"bufferView\":1,\"byteOffset\":0,\"componentType\":5123},\"values\":{\"bufferView\":2,\"byteOffset\":0}}},{\"bufferView\":3,\"componentType\":5122,\"normalized\":true,\"count\":1,\"type\":\"VEC3\"}]}"
  let gltf = @moongltf.load_json(text, strict=true)
  let vecs = @moongltf.read_accessor_vec3(gltf, 0)
  assert_eq(vecs.length(), 3)
  assert_eq(vecs[0], @moonmath.Vec3::new(0.0, 0.0, 0.0))
  assert_eq(vecs[1], @moonmath.Vec3::new(1.0, 2.0, 3.0))
  let q = @moongltf.read_accessor_vec3(gltf, 1)
  assert_eq(q[0], @moonmath.Vec3::new(-1.0, 0.0, 1.0))

  // Quantization pack round-trip
  let packed = @moongltf.quantize_i16_snorm([-1.0, 0.0, 1.0])
  assert_eq(packed.length(), 6)
  let upacked = @moongltf.quantize_u16_unorm([0.0, 0.5, 1.0])
  assert_eq(upacked.length(), 6)
}

///|
test "paged ByteSource, BufferResolver, meshopt encode/decode and filters" {
  let b = Buffer()
  @fixed.write_f32(b, 3.0, order=@fixed.Order::Little)
  @fixed.write_f32(b, 4.0, order=@fixed.Order::Little)
  @fixed.write_f32(b, 5.0, order=@fixed.Order::Little)
  let raw = b.to_bytes()
  let src = @slice.BytesSource::of(raw[:])
  let pts = @moongltf.read_source_vec3(src, 0L, 1)
  assert_eq(pts, [@moonmath.Vec3::new(3.0, 4.0, 5.0)])

  let resolver : MapResolver = { files: Map([("geom.bin", raw)]), }
  let resolved = @moongltf.resolve_uri_bytes("geom.bin", resolver)
  assert_eq(resolved.length(), 12)

  // meshopt vertex round-trip
  let enc_v = @moongltf.encode_meshopt_vertex(raw[:], 3, 4)
  let dec_v = @moongltf.decode_meshopt_vertex(enc_v[:], 3, 4)
  assert_eq(dec_v.length(), raw.length())
  for i = 0; i < raw.length(); i = i + 1 {
    assert_eq(dec_v[i], raw[i])
  }
  // meshopt index round-trip
  let ib = Buffer()
  for idx in [0, 1, 2, 2, 1, 3] {
    @fixed.write_u16(ib, idx, order=@fixed.Order::Little)
  }
  let iraw = ib.to_bytes()
  let enc_i = @moongltf.encode_meshopt_index(iraw[:], 6, 2)
  let dec_i = @moongltf.decode_meshopt_index(enc_i[:], 6, 2)
  for i = 0; i < iraw.length(); i = i + 1 {
    assert_eq(dec_i[i], iraw[i])
  }
}

///|
test "material extensions, punctual lights, cameras, cubic spline and tangents" {
  let doc_json =
    #|{
    #|  "asset": {"version": "2.0"},
    #|  "cameras": [{"name": "Main", "type": "perspective", "perspective": {"yfov": 0.9, "znear": 0.1}}],
    #|  "extensions": {
    #|    "KHR_lights_punctual": {"lights": [{"type": "spot", "intensity": 5.0, "spot": {"innerConeAngle": 0.2, "outerConeAngle": 0.6}}]},
    #|    "KHR_materials_variants": {"variants": [{"name": "Day"}, {"name": "Night"}]}
    #|  },
    #|  "nodes": [{"matrix": [1,0,0,0, 0,1,0,0, 0,0,1,0, 2,3,4,1], "camera": 0, "extensions": {"KHR_lights_punctual": {"light": 0}}}],
    #|  "materials": [{
    #|    "alphaMode": "MASK",
    #|    "alphaCutoff": 0.4,
    #|    "extensions": {
    #|      "KHR_materials_unlit": {},
    #|      "KHR_materials_clearcoat": {"clearcoatFactor": 0.8},
    #|      "KHR_materials_transmission": {"transmissionFactor": 0.5},
    #|      "KHR_materials_ior": {"ior": 1.45},
    #|      "KHR_materials_volume": {"thicknessFactor": 0.2},
    #|      "KHR_materials_sheen": {"sheenColorFactor": [0.5, 0.5, 0.5]},
    #|      "KHR_materials_emissive_strength": {"emissiveStrength": 3.0},
    #|      "KHR_materials_anisotropy": {"anisotropyStrength": 0.7}
    #|    }
    #|  }],
    #|  "extras": {"author": "moongltf"}
    #|}
  let gltf = @moongltf.load_json(doc_json, strict=true)
  assert_eq(gltf.cameras.length(), 1)
  assert_eq(gltf.lights.length(), 1)
  assert_eq(gltf.material_variants.length(), 2)
  let mat = gltf.materials[0]
  assert_eq(mat.ext.unlit, true)
  assert_eq(mat.ext.clearcoat.map(fn(c) { c.factor }), Some(0.8))
  assert_eq(mat.ext.transmission.map(fn(c) { c.factor }), Some(0.5))
  assert_eq(mat.ext.ior.map(fn(c) { c.ior }), Some(1.45))
  assert_eq(mat.ext.emissive_strength.map(fn(c) { c.strength }), Some(3.0))
  assert_eq(mat.ext.anisotropy.map(fn(c) { c.strength }), Some(0.7))
  let (t, _, s) = gltf.nodes[0].decompose_trs()
  assert_eq(t, [2.0, 3.0, 4.0])
  assert_eq(s, [1.0, 1.0, 1.0])

  // encode_json round-trip
  let re = @moongltf.load_json(@moongltf.encode_json(gltf))
  assert_eq(re.materials[0].ext.clearcoat.map(fn(c) { c.factor }), Some(0.8))
  assert_true(re.extras is Some(_))

  // Invalid spotlight cone angles rejected
  let bad_light = "{\"asset\":{\"version\":\"2.0\"},\"extensions\":{\"KHR_lights_punctual\":{\"lights\":[{\"type\":\"spot\",\"spot\":{\"innerConeAngle\":0.9,\"outerConeAngle\":0.5}}]}}}"
  let mut bad_spot = false
  ignore(@moongltf.load_json(bad_light)) catch {
    @moongltf.GltfError::InvalidAsset(_) => bad_spot = true
    _ => ()
  }
  assert_true(bad_spot)

  // CubicSpline interpolation
  let ab = Buffer()
  @fixed.write_f32(ab, 0.0, order=@fixed.Order::Little)
  @fixed.write_f32(ab, 1.0, order=@fixed.Order::Little)
  // t=0: (in=0, val=0, out=0), t=1: (in=0, val=10, out=0)
  for v in [0.0, 0.0, 0.0, 0.0, 10.0, 0.0] {
    @fixed.write_f32(ab, Float::from_double(v), order=@fixed.Order::Little)
  }
  let araw = ab.to_bytes()
  let auri = "data:application/octet-stream;base64," + @base64.encode(araw)
  let anim_doc = "{\"asset\":{\"version\":\"2.0\"},\"buffers\":[{\"byteLength\":32,\"uri\":\"" +
    auri +
    "\"}],\"bufferViews\":[{\"buffer\":0,\"byteOffset\":0,\"byteLength\":8},{\"buffer\":0,\"byteOffset\":8,\"byteLength\":24}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"},{\"bufferView\":1,\"componentType\":5126,\"count\":6,\"type\":\"SCALAR\"}],\"animations\":[{\"channels\":[{\"sampler\":0,\"target\":{\"path\":\"weights\"}}],\"samplers\":[{\"input\":0,\"output\":1,\"interpolation\":\"CUBICSPLINE\"}]}]}"
  let ag = @moongltf.load_json(anim_doc)
  let mid = @moongltf.sample_channel(ag, ag.animations[0], 0, 0.5)
  assert_eq(mid.length(), 1)
  assert_true((mid[0] - 5.0).abs() < 1.0e-5)

  // MikkTSpace tangents & smooth normals
  let pos = [
    @moonmath.Vec3::new(0.0, 0.0, 0.0),
    @moonmath.Vec3::new(1.0, 0.0, 0.0),
    @moonmath.Vec3::new(0.0, 1.0, 0.0),
  ]
  let uvs = [
    @moonmath.Vec2::new(0.0, 0.0),
    @moonmath.Vec2::new(1.0, 0.0),
    @moonmath.Vec2::new(0.0, 1.0),
  ]
  let idx : Array[UInt32] = [0U, 1U, 2U]
  let nrms = @moongltf.compute_normals(pos[:], idx[:])
  assert_eq(nrms[0], @moonmath.Vec3::new(0.0, 0.0, 1.0))
  let tans = @moongltf.compute_tangents(pos[:], nrms[:], uvs[:], idx[:])
  assert_eq(tans.length(), 3)
  assert_eq(tans[0].x, 1.0)
  assert_eq(tans[0].w, 1.0)
}
