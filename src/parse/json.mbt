///|
fn json_int_array(arr : Array[@json.Json]?) -> Array[Int32] {
  match arr {
    Some(xs) => {
      let out : Array[Int32] = []
      for x in xs {
        match @moonjson.as_int(x) {
          Some(v) => out.push(v)
          None => ()
        }
      }
      out
    }
    None => []
  }
}

///|
fn json_string_array(arr : Array[@json.Json]?) -> Array[String] {
  match arr {
    Some(xs) => {
      let out : Array[String] = []
      for x in xs {
        match @moonjson.as_string(x) {
          Some(v) => out.push(v)
          None => ()
        }
      }
      out
    }
    None => []
  }
}

///|
fn json_double_array(
  arr : Array[@json.Json]?,
  fallback : Array[Double],
) -> Array[Double] {
  match arr {
    Some(xs) => {
      let out : Array[Double] = []
      for x in xs {
        match @moonjson.as_double(x) {
          Some(v) => out.push(v)
          None => ()
        }
      }
      out
    }
    None => fallback
  }
}

///|
fn clamped_unit(raw : @json.Json) -> Double {
  let x = @moonjson.as_double(raw).unwrap_or(1.0)
  if x.is_nan() {
    1.0
  } else if x < 0.0 {
    0.0
  } else if x > 1.0 {
    1.0
  } else {
    x
  }
}

///|
fn parse_materials(
  root : @json.Json,
  limits : @spec.Limits,
  codecs : Array[&@spec.ExtensionCodec],
) -> Array[@spec.Material] raise @spec.GltfError {
  let materials : Array[@spec.Material] = []
  match @moonjson.get_array(root, "materials") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "materials")
      for m in xs {
        let pbr : @spec.PbrMetallicRoughness = match
          @moonjson.get_object(m, "pbrMetallicRoughness") {
          Some(obj) => {
            let bci = obj.get("baseColorTexture").bind(parse_tex_info)
            let mri = obj.get("metallicRoughnessTexture").bind(parse_tex_info)
            {
              base_color_factor: match obj.get("baseColorFactor") {
                Some(v) =>
                  json_double_array(@moonjson.as_array(v), [1.0, 1.0, 1.0, 1.0])
                None => [1.0, 1.0, 1.0, 1.0]
              },
              metallic_factor: match obj.get("metallicFactor") {
                Some(v) => clamped_unit(v)
                None => 1.0
              },
              roughness_factor: match obj.get("roughnessFactor") {
                Some(v) => clamped_unit(v)
                None => 1.0
              },
              base_color_texture: bci.map(fn(t) { t.index }),
              base_color_info: bci,
              metallic_roughness_texture: mri,
            }
          }
          None =>
            {
              base_color_factor: [1.0, 1.0, 1.0, 1.0],
              metallic_factor: 1.0,
              roughness_factor: 1.0,
              base_color_texture: None,
              base_color_info: None,
              metallic_roughness_texture: None,
            }
        }
        let alpha_mode : @spec.AlphaMode = match
          @moonjson.get_string(m, "alphaMode").unwrap_or("OPAQUE") {
          "MASK" => @spec.Mask
          "BLEND" => @spec.Blend
          _ => @spec.Opaque
        }
        let (mat_ext, raw_ext) = parse_material_extensions(m, codecs)
        materials.push({
          name: @moonjson.get_string(m, "name"),
          pbr,
          double_sided: @moonjson.get_bool(m, "doubleSided").unwrap_or(false),
          alpha_mode,
          alpha_cutoff: @moonjson.get_double(m, "alphaCutoff").unwrap_or(0.5),
          emissive_factor: json_double_array(
            @moonjson.get_array(m, "emissiveFactor"),
            [0.0, 0.0, 0.0],
          ),
          normal_texture: @moonjson.as_object(m)
          .bind(fn(o) { o.get("normalTexture") })
          .bind(parse_normal_tex_info),
          occlusion_texture: @moonjson.as_object(m)
          .bind(fn(o) { o.get("occlusionTexture") })
          .bind(parse_occlusion_tex_info),
          emissive_texture: @moonjson.as_object(m)
          .bind(fn(o) { o.get("emissiveTexture") })
          .bind(parse_tex_info),
          ext: mat_ext,
          raw_extensions: raw_ext,
          extras: @moonjson.as_object(m).bind(fn(o) { o.get("extras") }),
        })
      }
    }
    None => ()
  }
  materials
}

///|
/// Parse the JSON text of a glTF 2.0 asset with extensions and quota checks.
/// Set `strict=true` to also enforce cross-table index validation on load.
pub fn load_json(
  json_text : String,
  bin_chunk? : Bytes,
  resolver~ : &@spec.BufferResolver = @spec.DataUriResolver::new(),
  limits~ : @spec.Limits = @spec.limits,
  codecs~ : Array[&@spec.ExtensionCodec] = [],
  strict~ : Bool = false,
) -> @spec.Gltf raise @spec.GltfError {
  let root = @moonjson.loads(json_text[:], flavor=@moonjson.strict) catch {
    _ => raise MalformedJson("invalid glTF JSON")
  }
  let extensions_used = json_string_array(
    @moonjson.get_array(root, "extensionsUsed"),
  )
  let extensions_required = json_string_array(
    @moonjson.get_array(root, "extensionsRequired"),
  )
  for ext_name in extensions_required {
    if !is_supported_extension(ext_name, codecs) {
      raise UnsupportedExtension(ext_name)
    }
  }
  let asset_obj = @moonjson.get_object(root, "asset")
  let asset : @spec.Asset = {
    version: match asset_obj {
      Some(obj) => obj.get("version").bind(@moonjson.as_string).unwrap_or("2.0")
      None => "2.0"
    },
    generator: asset_obj.bind(fn(o) {
      o.get("generator").bind(@moonjson.as_string)
    }),
    copyright: asset_obj.bind(fn(o) {
      o.get("copyright").bind(@moonjson.as_string)
    }),
    min_version: asset_obj.bind(fn(o) {
      o.get("minVersion").bind(@moonjson.as_string)
    }),
  }
  let scenes : Array[@spec.Scene] = []
  match @moonjson.get_array(root, "scenes") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "scenes")
      for x in xs {
        scenes.push({
          name: @moonjson.get_string(x, "name"),
          nodes: json_int_array(@moonjson.get_array(x, "nodes")),
          extras: @moonjson.as_object(x).bind(fn(o) { o.get("extras") }),
        })
      }
    }
    None => ()
  }
  let buffer_views : Array[@spec.BufferView] = []
  match @moonjson.get_array(root, "bufferViews") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "bufferViews")
      for bv in xs {
        buffer_views.push({
          buffer: @moonjson.get_int(bv, "buffer").unwrap_or(0),
          byte_offset: @moonjson.get_int(bv, "byteOffset").unwrap_or(0),
          byte_length: @moonjson.get_int(bv, "byteLength").unwrap_or(0),
          byte_stride: @moonjson.get_int(bv, "byteStride"),
          target: @moonjson.get_int(bv, "target"),
          meshopt: parse_meshopt_view(bv),
        })
      }
    }
    None => ()
  }
  let images : Array[@spec.GltfImage] = []
  match @moonjson.get_array(root, "images") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "images")
      for img in xs {
        images.push({
          name: @moonjson.get_string(img, "name"),
          uri: @moonjson.get_string(img, "uri"),
          mime_type: @moonjson.get_string(img, "mimeType"),
          buffer_view: @moonjson.get_int(img, "bufferView"),
        })
      }
    }
    None => ()
  }
  let mut used_bytes = 0L
  let buffers : Array[Bytes] = []
  match @moonjson.get_array(root, "buffers") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "buffers")
      for i = 0; i < xs.length(); i = i + 1 {
        let b = xs[i]
        let payload : Bytes = match @moonjson.get_string(b, "uri") {
          Some(uri) => @buffer.resolve_uri_bytes(uri, resolver)
          None =>
            if i == 0 {
              match bin_chunk {
                Some(chunk) => {
                  let declared = @moonjson.get_int(b, "byteLength").unwrap_or(
                    chunk.length(),
                  )
                  if declared >= 0 && declared <= chunk.length() {
                    chunk[:declared].to_owned()
                  } else {
                    chunk
                  }
                }
                None => b""
              }
            } else {
              b""
            }
        }
        used_bytes = limits.check_buffer_budget(
          used_bytes,
          payload.length().to_int64(),
        )
        buffers.push(payload)
      }
    }
    None => ()
  }
  let raw_root_ext : Map[String, @json.Json] = Map([])
  match @moonjson.get_object(root, "extensions") {
    Some(exts) =>
      for k, v in exts {
        let mut decoded = v
        for c in codecs {
          if c.name() == k {
            decoded = c.decode(v)
          }
        }
        raw_root_ext[k] = decoded
      }
    None => ()
  }
  let nodes = parse_nodes(root, limits)
  validate_hierarchy(nodes, limits)
  let gltf : @spec.Gltf = {
    asset,
    scene: @moonjson.get_int(root, "scene"),
    scenes,
    nodes,
    meshes: parse_meshes(root, limits),
    materials: parse_materials(root, limits, codecs),
    skins: parse_skins(root, limits),
    animations: parse_animations(root, limits),
    cameras: parse_cameras(root, limits),
    samplers: parse_samplers(root, limits),
    textures: parse_textures(root, limits),
    buffer_views,
    accessors: parse_accessors(root, limits),
    images,
    buffers,
    extensions_used,
    extensions_required,
    lights: parse_lights(root),
    material_variants: parse_material_variants(root),
    raw_extensions: raw_root_ext,
    extras: @moonjson.as_object(root).bind(fn(o) { o.get("extras") }),
  }
  if strict {
    validate_gltf(gltf, limits~)
  }
  gltf
}
