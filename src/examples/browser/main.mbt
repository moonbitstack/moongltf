///|
let cached_doc : Ref[@moongltf.Gltf?] = { val: None, }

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
fn gltf_error_pair(e : @moongltf.GltfError) -> (String, String) {
  match e {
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
}

///|
fn gltf_error_json(e : @moongltf.GltfError) -> Json {
  let (kind, message) = gltf_error_pair(e)
  error_json(kind, message)
}

///|
fn describe_glb(bytes : Bytes, label : String) -> Json {
  let gltf = @moongltf.load_glb(bytes[:]) catch {
    e => {
      cached_doc.val = None
      return gltf_error_json(e)
    }
  }
  cached_doc.val = Some(gltf)
  describe(gltf, "GLB v2", label, bytes.length())
}

///|
fn describe_json_text(text : String, label : String) -> Json {
  let gltf = @moongltf.load_json(text) catch {
    e => {
      cached_doc.val = None
      return gltf_error_json(e)
    }
  }
  cached_doc.val = Some(gltf)
  describe(gltf, "glTF 2.0 JSON", label, @utf8.encode(text).length())
}

///|
/// Describe one built-in sample asset: `triangle`, `lantern`, `origami` or `basisu`.
#export_name("load_builtin")
pub fn load_builtin(kind : String) -> String {
  let document = match kind {
    "triangle" =>
      describe_glb(@moongltf.sample_triangle_glb(), "Triangle Rig (GLB)")
    "lantern" => describe_glb(lantern_glb(), "Lantern Rig (GLB)")
    "origami" => describe_json_text(origami_json(), "Origami Fold (glTF JSON)")
    "basisu" => describe_glb(basisu_glb(), "Basisu Lamp (GLB)")
    _ => {
      cached_doc.val = None
      error_json("UnknownAsset", "no built-in asset named \{kind}")
    }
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
  let basisu = basisu_glb()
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
    obj([
      ("id", Json::string("basisu")),
      ("label", Json::string("Basisu Lamp")),
      ("format", Json::string("GLB v2")),
      (
        "note",
        Json::string(
          "KHR_texture_basisu lamp where texture #0 falls back to PNG image #0 or resolves to embedded multi-mip ASTC KTX2 image #1.",
        ),
      ),
      ("bytes", int_json(basisu.length())),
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
    _ => {
      cached_doc.val = None
      return error_json(
        "InvalidBase64", "the input is neither glTF JSON starting with { nor valid base64 GLB",
      ).stringify()
    }
  }
  describe_glb(bytes, "Pasted GLB (base64)").stringify()
}

///|
/// Lazily resolve and decode a `<= 128 px` RGBA8 mip preview for `textures[texture_index]`
/// from the currently inspected `Gltf` document.
#export_name("preview_texture")
pub fn preview_texture(texture_index : Int32) -> String {
  decode_texture_preview(cached_doc.val, texture_index).stringify()
}
