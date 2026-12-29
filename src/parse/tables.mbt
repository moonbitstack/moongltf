///|
fn parse_cameras(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Camera] raise @spec.GltfError {
  let out : Array[@spec.Camera] = []
  match @moonjson.get_array(root, "cameras") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "cameras")
      for c in xs {
        let typ = @moonjson.get_string(c, "type").unwrap_or("perspective")
        let kind : @spec.CameraKind = if typ == "orthographic" {
          let o = @moonjson.as_object(c).bind(fn(m) { m.get("orthographic") })
          @spec.Orthographic({
            xmag: o
            .bind(fn(m) { @moonjson.get_double(m, "xmag") })
            .unwrap_or(1.0),
            ymag: o
            .bind(fn(m) { @moonjson.get_double(m, "ymag") })
            .unwrap_or(1.0),
            zfar: o
            .bind(fn(m) { @moonjson.get_double(m, "zfar") })
            .unwrap_or(100.0),
            znear: o
            .bind(fn(m) { @moonjson.get_double(m, "znear") })
            .unwrap_or(0.01),
          })
        } else {
          let p = @moonjson.as_object(c).bind(fn(m) { m.get("perspective") })
          @spec.Perspective({
            aspect_ratio: p.bind(fn(m) {
              @moonjson.get_double(m, "aspectRatio")
            }),
            yfov: p
            .bind(fn(m) { @moonjson.get_double(m, "yfov") })
            .unwrap_or(0.7853981633974483),
            zfar: p.bind(fn(m) { @moonjson.get_double(m, "zfar") }),
            znear: p
            .bind(fn(m) { @moonjson.get_double(m, "znear") })
            .unwrap_or(0.01),
          })
        }
        out.push({ name: @moonjson.get_string(c, "name"), kind, })
      }
    }
    None => ()
  }
  out
}

///|
fn parse_skins(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Skin] raise @spec.GltfError {
  let out : Array[@spec.Skin] = []
  match @moonjson.get_array(root, "skins") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "skins")
      for s in xs {
        out.push({
          name: @moonjson.get_string(s, "name"),
          inverse_bind_matrices: @moonjson.get_int(s, "inverseBindMatrices"),
          skeleton: @moonjson.get_int(s, "skeleton"),
          joints: json_int_array(@moonjson.get_array(s, "joints")),
        })
      }
    }
    None => ()
  }
  out
}

///|
fn parse_animations(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.AnimationClip] raise @spec.GltfError {
  let out : Array[@spec.AnimationClip] = []
  match @moonjson.get_array(root, "animations") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "animations")
      for a in xs {
        let channels : Array[@spec.AnimationChannel] = []
        match @moonjson.get_array(a, "channels") {
          Some(cs) =>
            for c in cs {
              let (target_node, target_path) = match
                @moonjson.get_object(c, "target") {
                Some(t) =>
                  (
                    t.get("node").bind(@moonjson.as_int),
                    t
                    .get("path")
                    .bind(@moonjson.as_string)
                    .unwrap_or("translation"),
                  )
                None => (None, "translation")
              }
              channels.push({
                sampler: @moonjson.get_int(c, "sampler").unwrap_or(0),
                target_node,
                target_path,
              })
            }
          None => ()
        }
        let samplers : Array[@spec.AnimationSampler] = []
        match @moonjson.get_array(a, "samplers") {
          Some(ss) =>
            for s in ss {
              samplers.push({
                input: @moonjson.get_int(s, "input").unwrap_or(0),
                output: @moonjson.get_int(s, "output").unwrap_or(0),
                interpolation: @moonjson.get_string(s, "interpolation").unwrap_or(
                  "LINEAR",
                ),
              })
            }
          None => ()
        }
        out.push({ name: @moonjson.get_string(a, "name"), channels, samplers, })
      }
    }
    None => ()
  }
  out
}

///|
fn parse_samplers(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.SamplerSpec] raise @spec.GltfError {
  let out : Array[@spec.SamplerSpec] = []
  match @moonjson.get_array(root, "samplers") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "samplers")
      for s in xs {
        out.push({
          name: @moonjson.get_string(s, "name"),
          mag_filter: @moonjson.get_int(s, "magFilter"),
          min_filter: @moonjson.get_int(s, "minFilter"),
          wrap_s: @moonjson.get_int(s, "wrapS").unwrap_or(10497),
          wrap_t: @moonjson.get_int(s, "wrapT").unwrap_or(10497),
        })
      }
    }
    None => ()
  }
  out
}

///|
fn parse_textures(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Texture] raise @spec.GltfError {
  let out : Array[@spec.Texture] = []
  match @moonjson.get_array(root, "textures") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "textures")
      for t in xs {
        let basisu : @spec.BasisuImage? = match
          @moonjson.get_object(t, "extensions") {
          Some(exts) =>
            match exts.get("KHR_texture_basisu") {
              Some(be) =>
                @moonjson.get_int(be, "source").map(fn(s) {
                  @spec.BasisuImage::{ source: s, }
                })
              None => None
            }
          None => None
        }
        out.push({
          name: @moonjson.get_string(t, "name"),
          sampler: @moonjson.get_int(t, "sampler"),
          source: @moonjson.get_int(t, "source"),
          basisu,
        })
      }
    }
    None => ()
  }
  out
}

///|
fn parse_accessors(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Accessor] raise @spec.GltfError {
  let out : Array[@spec.Accessor] = []
  match @moonjson.get_array(root, "accessors") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "accessors")
      for acc in xs {
        let sparse : @spec.SparseAccessor? = match
          @moonjson.get_object(acc, "sparse") {
          Some(so) => {
            let count = so.get("count").bind(@moonjson.as_int).unwrap_or(0)
            let idx_o = so.get("indices").bind(@moonjson.as_object)
            let val_o = so.get("values").bind(@moonjson.as_object)
            match (idx_o, val_o) {
              (Some(io), Some(vo)) =>
                Some({
                  count,
                  indices: {
                    buffer_view: io
                    .get("bufferView")
                    .bind(@moonjson.as_int)
                    .unwrap_or(0),
                    byte_offset: io
                    .get("byteOffset")
                    .bind(@moonjson.as_int)
                    .unwrap_or(0),
                    component_type: io
                    .get("componentType")
                    .bind(@moonjson.as_int)
                    .unwrap_or(5123),
                  },
                  values: {
                    buffer_view: vo
                    .get("bufferView")
                    .bind(@moonjson.as_int)
                    .unwrap_or(0),
                    byte_offset: vo
                    .get("byteOffset")
                    .bind(@moonjson.as_int)
                    .unwrap_or(0),
                  },
                })
              _ => None
            }
          }
          None => None
        }
        out.push({
          buffer_view: @moonjson.get_int(acc, "bufferView"),
          byte_offset: @moonjson.get_int(acc, "byteOffset").unwrap_or(0),
          component_type: @moonjson.get_int(acc, "componentType").unwrap_or(
            5126,
          ),
          normalized: @moonjson.get_bool(acc, "normalized").unwrap_or(false),
          count: @moonjson.get_int(acc, "count").unwrap_or(0),
          accessor_type: @moonjson.get_string(acc, "type").unwrap_or("SCALAR"),
          sparse,
          min: json_double_array(@moonjson.get_array(acc, "min"), []),
          max: json_double_array(@moonjson.get_array(acc, "max"), []),
        })
      }
    }
    None => ()
  }
  out
}
