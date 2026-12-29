///|
fn number_array(values : Array[Double]) -> @json.Json {
  @json.Json::array(values.map(fn(d) { @json.Json::number(d) }))
}

///|
fn int32_array(values : Array[Int32]) -> @json.Json {
  @json.Json::array(values.map(fn(n) { @json.Json::number(n.to_double()) }))
}

///|
fn encode_tex_transform(t : @spec.TextureTransform) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  m["offset"] = number_array(t.offset)
  m["rotation"] = @json.Json::number(t.rotation)
  m["scale"] = number_array(t.scale)
  match t.tex_coord {
    Some(tc) => m["texCoord"] = @json.Json::number(tc.to_double())
    None => ()
  }
  @json.Json::object(m)
}

///|
fn encode_tex_info(t : @spec.TextureInfo) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  m["index"] = @json.Json::number(t.index.to_double())
  if t.tex_coord != 0 {
    m["texCoord"] = @json.Json::number(t.tex_coord.to_double())
  }
  match t.transform {
    Some(tr) => {
      let ex : Map[String, @json.Json] = Map([])
      ex["KHR_texture_transform"] = encode_tex_transform(tr)
      m["extensions"] = @json.Json::object(ex)
    }
    None => ()
  }
  @json.Json::object(m)
}

///|
fn encode_normal_tex(t : @spec.NormalTextureInfo) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  m["index"] = @json.Json::number(t.index.to_double())
  if t.tex_coord != 0 {
    m["texCoord"] = @json.Json::number(t.tex_coord.to_double())
  }
  if t.scale != 1.0 {
    m["scale"] = @json.Json::number(t.scale)
  }
  match t.transform {
    Some(tr) => {
      let ex : Map[String, @json.Json] = Map([])
      ex["KHR_texture_transform"] = encode_tex_transform(tr)
      m["extensions"] = @json.Json::object(ex)
    }
    None => ()
  }
  @json.Json::object(m)
}

///|
fn encode_occlusion_tex(t : @spec.OcclusionTextureInfo) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  m["index"] = @json.Json::number(t.index.to_double())
  if t.tex_coord != 0 {
    m["texCoord"] = @json.Json::number(t.tex_coord.to_double())
  }
  if t.strength != 1.0 {
    m["strength"] = @json.Json::number(t.strength)
  }
  match t.transform {
    Some(tr) => {
      let ex : Map[String, @json.Json] = Map([])
      ex["KHR_texture_transform"] = encode_tex_transform(tr)
      m["extensions"] = @json.Json::object(ex)
    }
    None => ()
  }
  @json.Json::object(m)
}

///|
fn encode_material_json(mat : @spec.Material) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  match mat.name {
    Some(nm) => m["name"] = @json.Json::string(nm)
    None => ()
  }
  let pbr : Map[String, @json.Json] = Map([])
  pbr["baseColorFactor"] = number_array(mat.pbr.base_color_factor)
  pbr["metallicFactor"] = @json.Json::number(mat.pbr.metallic_factor)
  pbr["roughnessFactor"] = @json.Json::number(mat.pbr.roughness_factor)
  match mat.pbr.base_color_info {
    Some(ti) => pbr["baseColorTexture"] = encode_tex_info(ti)
    None =>
      match mat.pbr.base_color_texture {
        Some(tex) => {
          let tm : Map[String, @json.Json] = Map([])
          tm["index"] = @json.Json::number(tex.to_double())
          pbr["baseColorTexture"] = @json.Json::object(tm)
        }
        None => ()
      }
  }
  match mat.pbr.metallic_roughness_texture {
    Some(ti) => pbr["metallicRoughnessTexture"] = encode_tex_info(ti)
    None => ()
  }
  m["pbrMetallicRoughness"] = @json.Json::object(pbr)
  m["doubleSided"] = @json.Json::boolean(mat.double_sided)
  match mat.alpha_mode {
    @spec.Opaque => ()
    @spec.Mask => {
      m["alphaMode"] = @json.Json::string("MASK")
      m["alphaCutoff"] = @json.Json::number(mat.alpha_cutoff)
    }
    @spec.Blend => m["alphaMode"] = @json.Json::string("BLEND")
  }
  if mat.emissive_factor.length() == 3 &&
    (
      mat.emissive_factor[0] != 0.0 ||
      mat.emissive_factor[1] != 0.0 ||
      mat.emissive_factor[2] != 0.0
    ) {
    m["emissiveFactor"] = number_array(mat.emissive_factor)
  }
  match mat.normal_texture {
    Some(nt) => m["normalTexture"] = encode_normal_tex(nt)
    None => ()
  }
  match mat.occlusion_texture {
    Some(ot) => m["occlusionTexture"] = encode_occlusion_tex(ot)
    None => ()
  }
  match mat.emissive_texture {
    Some(et) => m["emissiveTexture"] = encode_tex_info(et)
    None => ()
  }
  if mat.raw_extensions.length() > 0 {
    m["extensions"] = @json.Json::object(mat.raw_extensions)
  }
  match mat.extras {
    Some(ex) => m["extras"] = ex
    None => ()
  }
  @json.Json::object(m)
}

///|
fn encode_buffer_views_json(views : Array[@spec.BufferView]) -> @json.Json {
  @json.Json::array(
    views.map(fn(bv) {
      let m : Map[String, @json.Json] = Map([])
      m["buffer"] = @json.Json::number(bv.buffer.to_double())
      m["byteOffset"] = @json.Json::number(bv.byte_offset.to_double())
      m["byteLength"] = @json.Json::number(bv.byte_length.to_double())
      match bv.byte_stride {
        Some(st) => m["byteStride"] = @json.Json::number(st.to_double())
        None => ()
      }
      match bv.target {
        Some(tg) => m["target"] = @json.Json::number(tg.to_double())
        None => ()
      }
      match bv.meshopt {
        Some(mv) => {
          let mo : Map[String, @json.Json] = Map([])
          mo["buffer"] = @json.Json::number(mv.buffer.to_double())
          mo["byteOffset"] = @json.Json::number(mv.byte_offset.to_double())
          mo["byteLength"] = @json.Json::number(mv.byte_length.to_double())
          mo["byteStride"] = @json.Json::number(mv.byte_stride.to_double())
          mo["count"] = @json.Json::number(mv.count.to_double())
          mo["mode"] = @json.Json::string(
            match mv.mode {
              @spec.Attributes => "ATTRIBUTES"
              @spec.Triangles => "TRIANGLES"
              @spec.Indices => "INDICES"
            },
          )
          match mv.filter {
            @spec.None => ()
            @spec.Octahedral => mo["filter"] = @json.Json::string("OCTAHEDRAL")
            @spec.Quaternion => mo["filter"] = @json.Json::string("QUATERNION")
            @spec.Exponential =>
              mo["filter"] = @json.Json::string("EXPONENTIAL")
          }
          let ex : Map[String, @json.Json] = Map([])
          ex["EXT_meshopt_compression"] = @json.Json::object(mo)
          m["extensions"] = @json.Json::object(ex)
        }
        None => ()
      }
      @json.Json::object(m)
    }),
  )
}

///|
fn encode_accessors_json(accs : Array[@spec.Accessor]) -> @json.Json {
  @json.Json::array(
    accs.map(fn(acc) {
      let m : Map[String, @json.Json] = Map([])
      match acc.buffer_view {
        Some(bv) => m["bufferView"] = @json.Json::number(bv.to_double())
        None => ()
      }
      m["byteOffset"] = @json.Json::number(acc.byte_offset.to_double())
      m["componentType"] = @json.Json::number(acc.component_type.to_double())
      if acc.normalized {
        m["normalized"] = @json.Json::boolean(true)
      }
      m["count"] = @json.Json::number(acc.count.to_double())
      m["type"] = @json.Json::string(acc.accessor_type)
      if acc.min.length() > 0 {
        m["min"] = number_array(acc.min)
      }
      if acc.max.length() > 0 {
        m["max"] = number_array(acc.max)
      }
      match acc.sparse {
        Some(sp) => {
          let sm : Map[String, @json.Json] = Map([])
          sm["count"] = @json.Json::number(sp.count.to_double())
          let im : Map[String, @json.Json] = Map([])
          im["bufferView"] = @json.Json::number(
            sp.indices.buffer_view.to_double(),
          )
          im["byteOffset"] = @json.Json::number(
            sp.indices.byte_offset.to_double(),
          )
          im["componentType"] = @json.Json::number(
            sp.indices.component_type.to_double(),
          )
          sm["indices"] = @json.Json::object(im)
          let vm : Map[String, @json.Json] = Map([])
          vm["bufferView"] = @json.Json::number(
            sp.values.buffer_view.to_double(),
          )
          vm["byteOffset"] = @json.Json::number(
            sp.values.byte_offset.to_double(),
          )
          sm["values"] = @json.Json::object(vm)
          m["sparse"] = @json.Json::object(sm)
        }
        None => ()
      }
      @json.Json::object(m)
    }),
  )
}

///|
fn encode_images_json(images : Array[@spec.GltfImage]) -> @json.Json {
  @json.Json::array(
    images.map(fn(img) {
      let m : Map[String, @json.Json] = Map([])
      match img.name {
        Some(nm) => m["name"] = @json.Json::string(nm)
        None => ()
      }
      match img.uri {
        Some(u) => m["uri"] = @json.Json::string(u)
        None => ()
      }
      match img.mime_type {
        Some(mt) => m["mimeType"] = @json.Json::string(mt)
        None => ()
      }
      match img.buffer_view {
        Some(bv) => m["bufferView"] = @json.Json::number(bv.to_double())
        None => ()
      }
      @json.Json::object(m)
    }),
  )
}
