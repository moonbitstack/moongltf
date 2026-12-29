///|
let known_extensions : Array[String] = [
  "KHR_materials_unlit", "KHR_materials_pbrSpecularGlossiness", "KHR_materials_clearcoat",
  "KHR_materials_transmission", "KHR_materials_ior", "KHR_materials_volume", "KHR_materials_sheen",
  "KHR_materials_emissive_strength", "KHR_materials_anisotropy", "KHR_materials_variants",
  "KHR_texture_transform", "KHR_texture_basisu", "KHR_lights_punctual", "KHR_mesh_quantization",
  "EXT_meshopt_compression", "EXT_mesh_gpu_instancing",
]

///|
fn is_supported_extension(
  name : String,
  codecs : Array[&@spec.ExtensionCodec],
) -> Bool {
  for k in known_extensions {
    if k == name {
      return true
    }
  }
  for c in codecs {
    if c.name() == name {
      return true
    }
  }
  false
}

///|
fn ext_double_array(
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
      if out.length() > 0 {
        out
      } else {
        fallback
      }
    }
    None => fallback
  }
}

///|
fn parse_texture_transform(obj : @json.Json) -> @spec.TextureTransform? {
  match @moonjson.get_object(obj, "extensions") {
    Some(exts) =>
      match exts.get("KHR_texture_transform") {
        Some(t) =>
          Some({
            offset: ext_double_array(@moonjson.get_array(t, "offset"), [
              0.0, 0.0,
            ]),
            rotation: @moonjson.get_double(t, "rotation").unwrap_or(0.0),
            scale: ext_double_array(@moonjson.get_array(t, "scale"), [1.0, 1.0]),
            tex_coord: @moonjson.get_int(t, "texCoord"),
          })
        None => None
      }
    None => None
  }
}

///|
fn parse_tex_info(raw : @json.Json) -> @spec.TextureInfo? {
  match @moonjson.get_int(raw, "index") {
    Some(index) =>
      Some({
        index,
        tex_coord: @moonjson.get_int(raw, "texCoord").unwrap_or(0),
        transform: parse_texture_transform(raw),
      })
    None => None
  }
}

///|
fn parse_normal_tex_info(raw : @json.Json) -> @spec.NormalTextureInfo? {
  match @moonjson.get_int(raw, "index") {
    Some(index) =>
      Some({
        index,
        tex_coord: @moonjson.get_int(raw, "texCoord").unwrap_or(0),
        scale: @moonjson.get_double(raw, "scale").unwrap_or(1.0),
        transform: parse_texture_transform(raw),
      })
    None => None
  }
}

///|
fn parse_occlusion_tex_info(raw : @json.Json) -> @spec.OcclusionTextureInfo? {
  match @moonjson.get_int(raw, "index") {
    Some(index) =>
      Some({
        index,
        tex_coord: @moonjson.get_int(raw, "texCoord").unwrap_or(0),
        strength: @moonjson.get_double(raw, "strength").unwrap_or(1.0),
        transform: parse_texture_transform(raw),
      })
    None => None
  }
}

///|
fn parse_material_extensions(
  mat_json : @json.Json,
  codecs : Array[&@spec.ExtensionCodec],
) -> (@spec.MaterialExtensions, Map[String, @json.Json]) raise @spec.GltfError {
  let raw_map : Map[String, @json.Json] = Map([])
  let mut unlit = false
  let mut spec_gloss : @spec.SpecGloss? = None
  let mut clearcoat : @spec.Clearcoat? = None
  let mut transmission : @spec.Transmission? = None
  let mut ior : @spec.Ior? = None
  let mut volume : @spec.Volume? = None
  let mut sheen : @spec.Sheen? = None
  let mut emissive_strength : @spec.EmissiveStrength? = None
  let mut anisotropy : @spec.Anisotropy? = None
  match @moonjson.get_object(mat_json, "extensions") {
    Some(exts) =>
      for k, v in exts {
        let mut decoded = v
        for c in codecs {
          if c.name() == k {
            decoded = c.decode(v)
          }
        }
        raw_map[k] = decoded
        match k {
          "KHR_materials_unlit" => unlit = true
          "KHR_materials_pbrSpecularGlossiness" =>
            spec_gloss = Some({
              diffuse_factor: ext_double_array(
                @moonjson.get_array(decoded, "diffuseFactor"),
                [1.0, 1.0, 1.0, 1.0],
              ),
              diffuse_texture: match
                @moonjson.get_object(decoded, "diffuseTexture") {
                Some(_) =>
                  @moonjson.as_object(decoded)
                  .bind(fn(o) { o.get("diffuseTexture") })
                  .bind(parse_tex_info)
                None => None
              },
              specular_factor: ext_double_array(
                @moonjson.get_array(decoded, "specularFactor"),
                [1.0, 1.0, 1.0],
              ),
              glossiness_factor: @moonjson.get_double(
                decoded, "glossinessFactor",
              ).unwrap_or(1.0),
              specular_glossiness_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("specularGlossinessTexture") })
              .bind(parse_tex_info),
            })
          "KHR_materials_clearcoat" =>
            clearcoat = Some({
              factor: @moonjson.get_double(decoded, "clearcoatFactor").unwrap_or(
                0.0,
              ),
              texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("clearcoatTexture") })
              .bind(parse_tex_info),
              roughness_factor: @moonjson.get_double(
                decoded, "clearcoatRoughnessFactor",
              ).unwrap_or(0.0),
              roughness_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("clearcoatRoughnessTexture") })
              .bind(parse_tex_info),
              normal_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("clearcoatNormalTexture") })
              .bind(parse_normal_tex_info),
            })
          "KHR_materials_transmission" =>
            transmission = Some({
              factor: @moonjson.get_double(decoded, "transmissionFactor").unwrap_or(
                0.0,
              ),
              texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("transmissionTexture") })
              .bind(parse_tex_info),
            })
          "KHR_materials_ior" =>
            ior = Some({
              ior: @moonjson.get_double(decoded, "ior").unwrap_or(1.5),
            })
          "KHR_materials_volume" =>
            volume = Some({
              thickness_factor: @moonjson.get_double(decoded, "thicknessFactor").unwrap_or(
                0.0,
              ),
              thickness_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("thicknessTexture") })
              .bind(parse_tex_info),
              attenuation_distance: @moonjson.get_double(
                decoded, "attenuationDistance",
              ).unwrap_or(1.0e30),
              attenuation_color: ext_double_array(
                @moonjson.get_array(decoded, "attenuationColor"),
                [1.0, 1.0, 1.0],
              ),
            })
          "KHR_materials_sheen" =>
            sheen = Some({
              color_factor: ext_double_array(
                @moonjson.get_array(decoded, "sheenColorFactor"),
                [0.0, 0.0, 0.0],
              ),
              color_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("sheenColorTexture") })
              .bind(parse_tex_info),
              roughness_factor: @moonjson.get_double(
                decoded, "sheenRoughnessFactor",
              ).unwrap_or(0.0),
              roughness_texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("sheenRoughnessTexture") })
              .bind(parse_tex_info),
            })
          "KHR_materials_emissive_strength" =>
            emissive_strength = Some({
              strength: @moonjson.get_double(decoded, "emissiveStrength").unwrap_or(
                1.0,
              ),
            })
          "KHR_materials_anisotropy" =>
            anisotropy = Some({
              strength: @moonjson.get_double(decoded, "anisotropyStrength").unwrap_or(
                0.0,
              ),
              rotation: @moonjson.get_double(decoded, "anisotropyRotation").unwrap_or(
                0.0,
              ),
              texture: @moonjson.as_object(decoded)
              .bind(fn(o) { o.get("anisotropyTexture") })
              .bind(parse_tex_info),
            })
          _ => ()
        }
      }
    None => ()
  }
  (
    {
      unlit,
      spec_gloss,
      clearcoat,
      transmission,
      ior,
      volume,
      sheen,
      emissive_strength,
      anisotropy,
    },
    raw_map,
  )
}

///|
fn parse_lights(
  root : @json.Json,
) -> Array[@spec.PunctualLight] raise @spec.GltfError {
  let out : Array[@spec.PunctualLight] = []
  let ext = match @moonjson.get_object(root, "extensions") {
    Some(exts) => exts.get("KHR_lights_punctual")
    None => None
  }
  let raw_lights = match ext {
    Some(e) => @moonjson.get_array(e, "lights")
    None => None
  }
  match raw_lights {
    Some(xs) =>
      for l in xs {
        let typ = @moonjson.get_string(l, "type").unwrap_or("point")
        let kind : @spec.LightKind = match typ {
          "directional" => @spec.Directional
          "spot" => {
            let spot = @moonjson.as_object(l).bind(fn(o) { o.get("spot") })
            let inner = match spot {
              Some(s) =>
                @moonjson.get_double(s, "innerConeAngle").unwrap_or(0.0)
              None => 0.0
            }
            let outer = match spot {
              Some(s) =>
                @moonjson.get_double(s, "outerConeAngle").unwrap_or(
                  0.7853981633974483,
                )
              None => 0.7853981633974483
            }
            if inner < 0.0 || inner >= outer || outer > 1.5707963267948966 {
              raise InvalidAsset("invalid spotlight cone angles")
            }
            @spec.Spot(inner_cone_angle=inner, outer_cone_angle=outer)
          }
          _ => @spec.Point
        }
        out.push({
          name: @moonjson.get_string(l, "name"),
          color: ext_double_array(@moonjson.get_array(l, "color"), [
            1.0, 1.0, 1.0,
          ]),
          intensity: @moonjson.get_double(l, "intensity").unwrap_or(1.0),
          kind,
          range: @moonjson.get_double(l, "range"),
        })
      }
    None => ()
  }
  out
}

///|
fn parse_material_variants(root : @json.Json) -> Array[@spec.MaterialVariant] {
  let out : Array[@spec.MaterialVariant] = []
  let ext = match @moonjson.get_object(root, "extensions") {
    Some(exts) => exts.get("KHR_materials_variants")
    None => None
  }
  let raw = match ext {
    Some(e) => @moonjson.get_array(e, "variants")
    None => None
  }
  match raw {
    Some(xs) =>
      for v in xs {
        out.push({ name: @moonjson.get_string(v, "name").unwrap_or(""), })
      }
    None => ()
  }
  out
}

///|
fn parse_meshopt_view(
  bv : @json.Json,
) -> @spec.MeshoptView? raise @spec.GltfError {
  let mv = match @moonjson.get_object(bv, "extensions") {
    Some(exts) => exts.get("EXT_meshopt_compression")
    None => None
  }
  match mv {
    Some(obj) => {
      let mode_str = @moonjson.get_string(obj, "mode").unwrap_or("ATTRIBUTES")
      let mode : @spec.MeshoptMode = match mode_str {
        "ATTRIBUTES" => @spec.Attributes
        "TRIANGLES" => @spec.Triangles
        "INDICES" => @spec.Indices
        _ => raise InvalidAsset("unknown meshopt mode: " + mode_str)
      }
      let filter_str = @moonjson.get_string(obj, "filter").unwrap_or("NONE")
      let filter : @spec.MeshoptFilter = match filter_str {
        "NONE" => @spec.None
        "OCTAHEDRAL" => @spec.Octahedral
        "QUATERNION" => @spec.Quaternion
        "EXPONENTIAL" => @spec.Exponential
        _ => raise InvalidAsset("unknown meshopt filter: " + filter_str)
      }
      Some({
        buffer: @moonjson.get_int(obj, "buffer").unwrap_or(0),
        byte_offset: @moonjson.get_int(obj, "byteOffset").unwrap_or(0),
        byte_length: @moonjson.get_int(obj, "byteLength").unwrap_or(0),
        byte_stride: @moonjson.get_int(obj, "byteStride").unwrap_or(0),
        count: @moonjson.get_int(obj, "count").unwrap_or(0),
        mode,
        filter,
      })
    }
    None => None
  }
}
