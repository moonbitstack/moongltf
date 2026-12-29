///|
fn obj(pairs : Array[(String, Json)]) -> Json {
  Json::object(Map(pairs))
}

///|
fn int_json(v : Int32) -> Json {
  Json::number(v.to_double())
}

///|
fn doubles_json(xs : Array[Double]) -> Json {
  Json::array(xs.map(fn(x) { Json::number(x) }))
}

///|
fn ints_json(xs : Array[Int32]) -> Json {
  Json::array(xs.map(fn(x) { int_json(x) }))
}

///|
fn floats_json(xs : Array[Float]) -> Json {
  Json::array(xs.map(fn(x) { Json::number(x.to_double()) }))
}

///|
fn opt_int_json(v : Int32?) -> Json {
  match v {
    Some(n) => int_json(n)
    None => Json::null()
  }
}

///|
fn opt_string_json(v : String?) -> Json {
  match v {
    Some(s) => Json::string(s)
    None => Json::null()
  }
}

///|
fn mode_name(mode : Int32) -> String {
  match mode {
    0 => "POINTS"
    1 => "LINES"
    2 => "LINE_LOOP"
    3 => "LINE_STRIP"
    4 => "TRIANGLES"
    5 => "TRIANGLE_STRIP"
    6 => "TRIANGLE_FAN"
    _ => "UNKNOWN"
  }
}

///|
fn error_json(kind : String, message : String) -> Json {
  obj([
    ("ok", Json::boolean(false)),
    (
      "error",
      obj([("kind", Json::string(kind)), ("message", Json::string(message))]),
    ),
  ])
}

///|
fn gltf_error_json(e : @moongltf.GltfError) -> Json {
  let (kind, message) = match e {
    @moongltf.GltfError::InvalidMagic(v) =>
      ("InvalidMagic", "GLB magic is not glTF (found \{v})")
    @moongltf.GltfError::UnsupportedVersion(v) =>
      ("UnsupportedVersion", "GLB version \{v} is not 2")
    @moongltf.GltfError::Truncated(m) => ("Truncated", m)
    @moongltf.GltfError::MalformedJson(m) => ("MalformedJson", m)
    @moongltf.GltfError::InvalidDataUri(m) => ("InvalidDataUri", m)
    @moongltf.GltfError::InvalidAccessor(m) => ("InvalidAccessor", m)
    @moongltf.GltfError::InvalidImage(m) => ("InvalidImage", m)
    @moongltf.GltfError::UnsupportedExtension(m) => ("UnsupportedExtension", m)
    @moongltf.GltfError::Exceeded(m) => ("Exceeded", m)
    @moongltf.GltfError::InvalidAsset(m) => ("InvalidAsset", m)
    @moongltf.GltfError::PathDenied(m) => ("PathDenied", m)
    @moongltf.GltfError::IoError(m) => ("IoError", m)
  }
  error_json(kind, message)
}

///|
fn accessor_at(gltf : @moongltf.Gltf, index : Int32) -> @moongltf.Accessor? {
  if index >= 0 && index < gltf.accessors.length() {
    Some(gltf.accessors[index])
  } else {
    None
  }
}

///|
fn scene_json(s : @moongltf.Scene) -> Json {
  obj([("name", opt_string_json(s.name)), ("nodes", ints_json(s.nodes))])
}

///|
fn node_json(index : Int32, n : @moongltf.Node) -> Json {
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(n.name)),
    ("mesh", opt_int_json(n.mesh)),
    ("skin", opt_int_json(n.skin)),
    ("children", ints_json(n.children)),
    ("translation", doubles_json(n.translation)),
    ("rotation", doubles_json(n.rotation)),
    ("scale", doubles_json(n.scale)),
  ])
}

///|
fn primitive_json(gltf : @moongltf.Gltf, prim : @moongltf.Primitive) -> Json {
  let attrs : Map[String, Json] = Map([])
  for k, v in prim.attributes {
    attrs[k] = int_json(v)
  }
  let vertex_count = match prim.attributes.get("POSITION") {
    Some(acc_idx) =>
      match accessor_at(gltf, acc_idx) {
        Some(a) => Some(a.count)
        None => None
      }
    None => None
  }
  let index_count = match prim.indices {
    Some(idx) =>
      match accessor_at(gltf, idx) {
        Some(a) => Some(a.count)
        None => None
      }
    None => None
  }
  obj([
    ("attributes", Json::object(attrs)),
    ("indices", opt_int_json(prim.indices)),
    ("material", opt_int_json(prim.material)),
    ("mode", int_json(prim.mode)),
    ("mode_name", Json::string(mode_name(prim.mode))),
    ("vertex_count", opt_int_json(vertex_count)),
    ("index_count", opt_int_json(index_count)),
  ])
}

///|
fn mesh_json(gltf : @moongltf.Gltf, index : Int32) -> Json {
  let mesh = gltf.meshes[index]
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(mesh.name)),
    (
      "primitives",
      Json::array(mesh.primitives.map(fn(p) { primitive_json(gltf, p) })),
    ),
  ])
}

///|
fn material_json(index : Int32, mat : @moongltf.Material) -> Json {
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(mat.name)),
    ("doublesided", Json::boolean(mat.double_sided)),
    (
      "pbr",
      obj([
        ("base_color_factor", doubles_json(mat.pbr.base_color_factor)),
        ("metallic_factor", Json::number(mat.pbr.metallic_factor)),
        ("roughness_factor", Json::number(mat.pbr.roughness_factor)),
        ("base_color_texture", opt_int_json(mat.pbr.base_color_texture)),
      ]),
    ),
  ])
}

///|
fn skin_json(gltf : @moongltf.Gltf, index : Int32) -> Json {
  let skin = gltf.skins[index]
  let joint_names : Array[Json] = []
  for j in skin.joints {
    let name = if j >= 0 && j < gltf.nodes.length() {
      opt_string_json(gltf.nodes[j].name)
    } else {
      Json::null()
    }
    joint_names.push(name)
  }
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(skin.name)),
    ("joints", ints_json(skin.joints)),
    ("joint_names", Json::array(joint_names)),
    ("inverse_bind_matrices", opt_int_json(skin.inverse_bind_matrices)),
  ])
}

///|
fn sampler_json(
  gltf : @moongltf.Gltf,
  sampler : @moongltf.AnimationSampler,
) -> Json {
  let mut times : Array[Float] = []
  match accessor_at(gltf, sampler.input) {
    Some(acc) =>
      if acc.accessor_type == "SCALAR" && acc.count <= 2048 {
        times = @moongltf.read_accessor_f32(gltf, sampler.input) catch {
          _ => []
        }
      }
    None => ()
  }
  let mut outputs : Array[Float] = []
  match accessor_at(gltf, sampler.output) {
    Some(acc) =>
      if acc.count * 4 <= 4096 {
        outputs = @moongltf.read_accessor_f32(gltf, sampler.output) catch {
          _ => []
        }
      }
    None => ()
  }
  obj([
    ("input", int_json(sampler.input)),
    ("output", int_json(sampler.output)),
    ("interpolation", Json::string(sampler.interpolation)),
    ("times", floats_json(times)),
    ("values", floats_json(outputs)),
  ])
}

///|
fn animation_json(gltf : @moongltf.Gltf, index : Int32) -> Json {
  let clip = gltf.animations[index]
  let channels = clip.channels.map(fn(c) {
    obj([
      ("sampler", int_json(c.sampler)),
      ("node", opt_int_json(c.target_node)),
      ("path", Json::string(c.target_path)),
    ])
  })
  let samplers = clip.samplers.map(fn(s) { sampler_json(gltf, s) })
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(clip.name)),
    ("channels", Json::array(channels)),
    ("samplers", Json::array(samplers)),
  ])
}

///|
fn image_json(index : Int32, img : @moongltf.GltfImage) -> Json {
  let uri_kind = match img.uri {
    Some(u) =>
      if u.has_prefix("data:") {
        Json::string("data")
      } else {
        Json::string("external")
      }
    None =>
      match img.buffer_view {
        Some(_) => Json::string("bufferView")
        None => Json::string("none")
      }
  }
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(img.name)),
    ("mime_type", opt_string_json(img.mime_type)),
    ("uri_kind", uri_kind),
    ("buffer_view", opt_int_json(img.buffer_view)),
  ])
}

///|
fn bounds_json(gltf : @moongltf.Gltf, mesh_index : Int32) -> Json {
  let b = @moongltf.mesh_bounds(gltf, mesh_index) catch {
    _ =>
      @moonmath.Aabb3::new(
        @moonmath.Vec3::new(0.0, 0.0, 0.0),
        @moonmath.Vec3::new(0.0, 0.0, 0.0),
      )
  }
  obj([
    (
      "min",
      doubles_json([
        b.min.x.to_double(),
        b.min.y.to_double(),
        b.min.z.to_double(),
      ]),
    ),
    (
      "max",
      doubles_json([
        b.max.x.to_double(),
        b.max.y.to_double(),
        b.max.z.to_double(),
      ]),
    ),
  ])
}

///|
fn primitive_geometry(
  gltf : @moongltf.Gltf,
  prim : @moongltf.Primitive,
) -> Json {
  let positions : Array[Double] = []
  let indices : Array[Double] = []
  let mut limited = false
  match prim.attributes.get("POSITION") {
    Some(acc_idx) =>
      match accessor_at(gltf, acc_idx) {
        Some(acc) =>
          if acc.count <= 4096 {
            let xs : Array[Float] = @moongltf.read_accessor_f32(gltf, acc_idx) catch {
              _ => []
            }
            for v in xs {
              positions.push(v.to_double())
            }
          } else {
            limited = true
          }
        None => ()
      }
    None => ()
  }
  if positions.length() > 0 {
    match prim.indices {
      Some(idx) =>
        match accessor_at(gltf, idx) {
          Some(acc) =>
            if acc.count <= 60000 {
              if acc.component_type == 5125 {
                let xs : Array[UInt32] = @moongltf.read_accessor_u32(gltf, idx) catch {
                  _ => []
                }
                for v in xs {
                  indices.push(v.to_double())
                }
              } else {
                let xs : Array[Int32] = @moongltf.read_accessor_u16(gltf, idx) catch {
                  _ => []
                }
                for v in xs {
                  indices.push(v.to_double())
                }
              }
            } else {
              limited = true
            }
          None => ()
        }
      None => ()
    }
  }
  obj([
    ("positions", doubles_json(positions)),
    ("indices", doubles_json(indices)),
    ("limited", Json::boolean(limited)),
  ])
}

///|
fn geometry_json(gltf : @moongltf.Gltf, mesh_index : Int32) -> Json {
  let mesh = gltf.meshes[mesh_index]
  obj([
    ("mesh", int_json(mesh_index)),
    ("bounds", bounds_json(gltf, mesh_index)),
    (
      "primitives",
      Json::array(mesh.primitives.map(fn(p) { primitive_geometry(gltf, p) })),
    ),
  ])
}

///|
fn describe(
  gltf : @moongltf.Gltf,
  format : String,
  label : String,
  bytes : Int32,
) -> Json {
  let mut primitive_total = 0
  for m in gltf.meshes {
    primitive_total = primitive_total + m.primitives.length()
  }
  let counts = obj([
    ("scenes", int_json(gltf.scenes.length())),
    ("nodes", int_json(gltf.nodes.length())),
    ("meshes", int_json(gltf.meshes.length())),
    ("primitives", int_json(primitive_total)),
    ("materials", int_json(gltf.materials.length())),
    ("skins", int_json(gltf.skins.length())),
    ("animations", int_json(gltf.animations.length())),
    ("accessors", int_json(gltf.accessors.length())),
    ("buffer_views", int_json(gltf.buffer_views.length())),
    ("buffers", int_json(gltf.buffers.length())),
    ("images", int_json(gltf.images.length())),
  ])
  obj([
    ("ok", Json::boolean(true)),
    ("format", Json::string(format)),
    (
      "source",
      obj([("label", Json::string(label)), ("bytes", int_json(bytes))]),
    ),
    (
      "asset",
      obj([
        ("version", Json::string(gltf.asset.version)),
        ("generator", opt_string_json(gltf.asset.generator)),
      ]),
    ),
    ("counts", counts),
    ("scene", opt_int_json(gltf.scene)),
    ("scenes", Json::array(gltf.scenes.map(fn(s) { scene_json(s) }))),
    ("nodes", Json::array(gltf.nodes.mapi(fn(i, n) { node_json(i, n) }))),
    ("meshes", Json::array(gltf.meshes.mapi(fn(i, _m) { mesh_json(gltf, i) }))),
    (
      "materials",
      Json::array(gltf.materials.mapi(fn(i, m) { material_json(i, m) })),
    ),
    ("skins", Json::array(gltf.skins.mapi(fn(i, _s) { skin_json(gltf, i) }))),
    (
      "animations",
      Json::array(gltf.animations.mapi(fn(i, _a) { animation_json(gltf, i) })),
    ),
    ("images", Json::array(gltf.images.mapi(fn(i, img) { image_json(i, img) }))),
    (
      "geometry",
      Json::array(gltf.meshes.mapi(fn(i, _m) { geometry_json(gltf, i) })),
    ),
  ])
}

///|
fn describe_glb(bytes : Bytes, label : String) -> Json {
  let gltf = @moongltf.load_glb(bytes[:]) catch {
    e => return gltf_error_json(e)
  }
  describe(gltf, "GLB v2", label, bytes.length())
}

///|
fn describe_json_text(text : String, label : String) -> Json {
  let gltf = @moongltf.load_json(text) catch { e => return gltf_error_json(e) }
  describe(gltf, "glTF 2.0 JSON", label, @utf8.encode(text).length())
}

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
  let bin = lantern_binary()
  let doc = @moongltf.load_json(lantern_json_with(bin.length()), bin_chunk=bin) catch {
    _ => return b""
  }
  @moongltf.encode_glb(doc)
}

///|
let origami_vertices : Array[Double] = [
  0.0, 1.1, 0.0, 1.0, -0.55, 1.0, 1.0, -0.55, -1.0, -1.0, -0.55, -1.0, -1.0, -0.55,
  1.0,
]

///|
let origami_indices : Array[Int32] = [
  0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 1, 1, 4, 3, 1, 3, 2,
]

///|
let origami_png : String = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP43+DwHwAHAAK/K9fH4gAAAABJRU5ErkJggg=="

///|
fn origami_binary() -> Bytes {
  let buf = Buffer()
  append_f32(buf, origami_vertices)
  append_u16(buf, origami_indices)
  append_f32(buf, [0.0, 1.0])
  append_f32(buf, [0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0])
  buf.to_bytes()
}

///|
fn origami_json() -> String {
  let uri = "data:application/octet-stream;base64," +
    @base64.encode(origami_binary())
  "{\"asset\":{\"version\":\"2.0\",\"generator\":\"moongltf inspector\"}," +
  "\"scene\":0," +
  "\"scenes\":[{\"name\":\"Origami\",\"nodes\":[0]}]," +
  "\"nodes\":[" +
  "{\"name\":\"Fold\",\"mesh\":0,\"children\":[1],\"translation\":[0.0,0.0,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[1.0,1.0,1.0]}," +
  "{\"name\":\"Tip\",\"translation\":[0.0,0.8,0.0],\"rotation\":[0.0,0.0,0.0,1.0],\"scale\":[0.5,0.5,0.5]}" +
  "]," +
  "\"meshes\":[{\"name\":\"Pyramid\",\"primitives\":[{\"attributes\":{\"POSITION\":0},\"indices\":1,\"material\":0,\"mode\":4}]}]," +
  "\"materials\":[{\"name\":\"Folded Paper\",\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.25,0.62,0.88,1.0],\"metallicFactor\":0.0,\"roughnessFactor\":0.82,\"baseColorTexture\":{\"index\":0}},\"doubleSided\":true}]," +
  "\"animations\":[{\"name\":\"Tilt\",\"channels\":[{\"sampler\":0,\"target\":{\"node\":0,\"path\":\"rotation\"}}],\"samplers\":[{\"input\":2,\"output\":3,\"interpolation\":\"LINEAR\"}]}]," +
  "\"images\":[{\"name\":\"Swatch\",\"mimeType\":\"image/png\",\"uri\":\"data:image/png;base64," +
  origami_png +
  "\"}]," +
  "\"bufferViews\":[" +
  "{\"buffer\":0,\"byteOffset\":0,\"byteLength\":60}," +
  "{\"buffer\":0,\"byteOffset\":60,\"byteLength\":36}," +
  "{\"buffer\":0,\"byteOffset\":96,\"byteLength\":8}," +
  "{\"buffer\":0,\"byteOffset\":104,\"byteLength\":32}" +
  "]," +
  "\"accessors\":[" +
  "{\"bufferView\":0,\"componentType\":5126,\"count\":5,\"type\":\"VEC3\"}," +
  "{\"bufferView\":1,\"componentType\":5123,\"count\":18,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":2,\"componentType\":5126,\"count\":2,\"type\":\"SCALAR\"}," +
  "{\"bufferView\":3,\"componentType\":5126,\"count\":2,\"type\":\"VEC4\"}" +
  "]," +
  "\"buffers\":[{\"byteLength\":" +
  origami_binary().length().to_string() +
  ",\"uri\":\"" +
  uri +
  "\"}]}"
}

///|
/// Describe one built-in sample asset: `triangle`, `lantern` or `origami`.
#export_name("load_builtin")
pub fn load_builtin(kind : String) -> String {
  let document = match kind {
    "triangle" =>
      describe_glb(@moongltf.sample_triangle_glb(), "Triangle Rig (GLB)")
    "lantern" => describe_glb(lantern_glb(), "Lantern Rig (GLB)")
    "origami" => describe_json_text(origami_json(), "Origami Fold (glTF JSON)")
    _ => error_json("UnknownAsset", "no built-in asset named \{kind}")
  }
  document.stringify()
}

///|
/// The built-in sample list, with byte sizes measured from the real payloads.
#export_name("builtin_catalog")
pub fn builtin_catalog() -> String {
  let triangle = @moongltf.sample_triangle_glb()
  let lantern = lantern_glb()
  let origami = origami_json()
  Json::array([
    obj([
      ("id", Json::string("triangle")),
      ("label", Json::string("Triangle Rig")),
      ("format", Json::string("GLB v2")),
      (
        "note",
        Json::string(
          "Library sample: one PBR triangle, one skin and one rotation channel.",
        ),
      ),
      ("bytes", int_json(triangle.length())),
    ]),
    obj([
      ("id", Json::string("lantern")),
      ("label", Json::string("Lantern Rig")),
      ("format", Json::string("GLB v2")),
      (
        "note",
        Json::string(
          "Encoded from a scene graph: parent, two child nodes, brass and lacquer materials, a two-joint skin and a hover clip.",
        ),
      ),
      ("bytes", int_json(lantern.length())),
    ]),
    obj([
      ("id", Json::string("origami")),
      ("label", Json::string("Origami Fold")),
      ("format", Json::string("glTF 2.0 JSON")),
      (
        "note",
        Json::string(
          "JSON document with a base64 buffer data URI, an embedded PNG image and a tilt animation.",
        ),
      ),
      ("bytes", int_json(@utf8.encode(origami).length())),
    ]),
  ]).stringify()
}

///|
/// Inspect pasted input: glTF JSON text (starting with `{`) or a GLB container
/// encoded as base64. Returns the same JSON shape as `load_builtin`.
#export_name("inspect_input")
pub fn inspect_input(text : String) -> String {
  if text.has_prefix("{") {
    return describe_json_text(text, "Pasted glTF JSON").stringify()
  }
  let bytes = @base64.decode(text[:], whitespace=true) catch {
    _ =>
      return error_json(
        "InvalidBase64", "the input is neither glTF JSON starting with { nor valid base64 GLB",
      ).stringify()
  }
  describe_glb(bytes, "Pasted GLB (base64)").stringify()
}
