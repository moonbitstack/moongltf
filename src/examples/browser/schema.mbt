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
    Some(acc_idx) => accessor_at(gltf, acc_idx).map(fn(a) { a.count })
    None => None
  }
  let index_count = match prim.indices {
    Some(idx) => accessor_at(gltf, idx).map(fn(a) { a.count })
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
fn texture_json(index : Int32, tex : @moongltf.Texture) -> Json {
  let basisu_source = tex.basisu.map(fn(b) { b.source })
  let resolved_image = match (basisu_source, tex.source) {
    (Some(b), _) => Some(b)
    (None, Some(s)) => Some(s)
    (None, None) => None
  }
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(tex.name)),
    ("sampler", opt_int_json(tex.sampler)),
    ("source", opt_int_json(tex.source)),
    ("basisu_source", opt_int_json(basisu_source)),
    ("resolved_image", opt_int_json(resolved_image)),
  ])
}

///|
fn skin_json(gltf : @moongltf.Gltf, index : Int32) -> Json {
  let skin = gltf.skins[index]
  let joint_names = skin.joints.map(fn(j) {
    if j >= 0 && j < gltf.nodes.length() {
      opt_string_json(gltf.nodes[j].name)
    } else {
      Json::null()
    }
  })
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
    Some(acc) if acc.accessor_type == "SCALAR" && acc.count <= 2048 =>
      times = @moongltf.read_accessor_f32(gltf, sampler.input) catch { _ => [] }
    _ => ()
  }
  let mut outputs : Array[Float] = []
  match accessor_at(gltf, sampler.output) {
    Some(acc) if acc.count * 4 <= 4096 =>
      outputs = @moongltf.read_accessor_f32(gltf, sampler.output) catch {
        _ => []
      }
    _ => ()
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
  obj([
    ("index", int_json(index)),
    ("name", opt_string_json(clip.name)),
    ("channels", Json::array(channels)),
    (
      "samplers",
      Json::array(clip.samplers.map(fn(s) { sampler_json(gltf, s) })),
    ),
  ])
}

///|
fn image_json(index : Int32, img : @moongltf.GltfImage) -> Json {
  let uri_kind = match img.uri {
    Some(u) =>
      Json::string(if u.has_prefix("data:") { "data" } else { "external" })
    None =>
      Json::string(
        if img.buffer_view is Some(_) {
          "bufferView"
        } else {
          "none"
        },
      )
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
        Some(acc) if acc.count <= 4096 => {
          let xs = @moongltf.read_accessor_f32(gltf, acc_idx) catch { _ => [] }
          for v in xs {
            positions.push(v.to_double())
          }
        }
        Some(_) => limited = true
        None => ()
      }
    None => ()
  }
  if positions.length() > 0 {
    match prim.indices {
      Some(idx) =>
        match accessor_at(gltf, idx) {
          Some(acc) if acc.count <= 60000 =>
            if acc.component_type == 5125 {
              let xs = @moongltf.read_accessor_u32(gltf, idx) catch { _ => [] }
              for v in xs {
                indices.push(v.to_double())
              }
            } else {
              let xs = @moongltf.read_accessor_u16(gltf, idx) catch { _ => [] }
              for v in xs {
                indices.push(v.to_double())
              }
            }
          Some(_) => limited = true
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
    ("textures", int_json(gltf.textures.length())),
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
    ("extensions_used", Json::array(gltf.extensions_used.map(Json::string))),
    ("counts", counts),
    ("scene", opt_int_json(gltf.scene)),
    ("scenes", Json::array(gltf.scenes.map(scene_json))),
    ("nodes", Json::array(gltf.nodes.mapi(node_json))),
    ("meshes", Json::array(gltf.meshes.mapi(fn(i, _m) { mesh_json(gltf, i) }))),
    ("materials", Json::array(gltf.materials.mapi(material_json))),
    ("textures", Json::array(gltf.textures.mapi(texture_json))),
    ("skins", Json::array(gltf.skins.mapi(fn(i, _s) { skin_json(gltf, i) }))),
    (
      "animations",
      Json::array(gltf.animations.mapi(fn(i, _a) { animation_json(gltf, i) })),
    ),
    ("images", Json::array(gltf.images.mapi(image_json))),
    (
      "geometry",
      Json::array(gltf.meshes.mapi(fn(i, _m) { geometry_json(gltf, i) })),
    ),
  ])
}
