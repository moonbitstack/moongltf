///|
fn number_array(values : Array[Double]) -> @json.Json {
  @json.Json::array(values.map(fn(d) { @json.Json::number(d) }))
}

///|
fn int32_array(values : Array[Int32]) -> @json.Json {
  @json.Json::array(values.map(fn(n) { @json.Json::number(n.to_double()) }))
}

///|
/// Encode a parsed document as a GLB v2 container.
///
/// The JSON chunk carries the asset, scenes, nodes with their transforms,
/// meshes, materials, skins, animations, bufferViews, accessors and images.
/// The first buffer is written as the BIN chunk; any further non-empty buffers
/// are embedded as base64 `data:` URIs so the container stays self-contained.
pub fn encode_glb(gltf : Gltf) -> Bytes {
  let obj : Map[String, @json.Json] = Map([])
  let asset_map : Map[String, @json.Json] = Map([])
  asset_map["version"] = @json.Json::string(gltf.asset.version)
  match gltf.asset.generator {
    Some(g) => asset_map["generator"] = @json.Json::string(g)
    None => ()
  }
  obj["asset"] = @json.Json::object(asset_map)
  match gltf.scene {
    Some(s) => obj["scene"] = @json.Json::number(s.to_double())
    None => ()
  }
  if gltf.scenes.length() > 0 {
    obj["scenes"] = @json.Json::array(
      gltf.scenes.map(fn(s) {
        let m : Map[String, @json.Json] = Map([])
        match s.name {
          Some(n) => m["name"] = @json.Json::string(n)
          None => ()
        }
        m["nodes"] = int32_array(s.nodes)
        @json.Json::object(m)
      }),
    )
  }
  if gltf.nodes.length() > 0 {
    obj["nodes"] = @json.Json::array(
      gltf.nodes.map(fn(n) {
        let m : Map[String, @json.Json] = Map([])
        match n.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        match n.mesh {
          Some(ms) => m["mesh"] = @json.Json::number(ms.to_double())
          None => ()
        }
        match n.skin {
          Some(sk) => m["skin"] = @json.Json::number(sk.to_double())
          None => ()
        }
        if n.children.length() > 0 {
          m["children"] = int32_array(n.children)
        }
        m["translation"] = number_array(n.translation)
        m["rotation"] = number_array(n.rotation)
        m["scale"] = number_array(n.scale)
        @json.Json::object(m)
      }),
    )
  }
  if gltf.meshes.length() > 0 {
    obj["meshes"] = @json.Json::array(
      gltf.meshes.map(fn(mesh) {
        let m : Map[String, @json.Json] = Map([])
        match mesh.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        m["primitives"] = @json.Json::array(
          mesh.primitives.map(fn(p) {
            let pm : Map[String, @json.Json] = Map([])
            let attrs : Map[String, @json.Json] = Map([])
            for k, v in p.attributes {
              attrs[k] = @json.Json::number(v.to_double())
            }
            pm["attributes"] = @json.Json::object(attrs)
            match p.indices {
              Some(ix) => pm["indices"] = @json.Json::number(ix.to_double())
              None => ()
            }
            match p.material {
              Some(mt) => pm["material"] = @json.Json::number(mt.to_double())
              None => ()
            }
            pm["mode"] = @json.Json::number(p.mode.to_double())
            @json.Json::object(pm)
          }),
        )
        @json.Json::object(m)
      }),
    )
  }
  if gltf.materials.length() > 0 {
    obj["materials"] = @json.Json::array(
      gltf.materials.map(fn(mat) {
        let m : Map[String, @json.Json] = Map([])
        match mat.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        let pbr : Map[String, @json.Json] = Map([])
        pbr["baseColorFactor"] = number_array(mat.pbr.base_color_factor)
        pbr["metallicFactor"] = @json.Json::number(mat.pbr.metallic_factor)
        pbr["roughnessFactor"] = @json.Json::number(mat.pbr.roughness_factor)
        match mat.pbr.base_color_texture {
          Some(tex) => {
            let tm : Map[String, @json.Json] = Map([])
            tm["index"] = @json.Json::number(tex.to_double())
            pbr["baseColorTexture"] = @json.Json::object(tm)
          }
          None => ()
        }
        m["pbrMetallicRoughness"] = @json.Json::object(pbr)
        m["doubleSided"] = @json.Json::boolean(mat.double_sided)
        @json.Json::object(m)
      }),
    )
  }
  if gltf.skins.length() > 0 {
    obj["skins"] = @json.Json::array(
      gltf.skins.map(fn(sk) {
        let m : Map[String, @json.Json] = Map([])
        match sk.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        match sk.inverse_bind_matrices {
          Some(ibm) =>
            m["inverseBindMatrices"] = @json.Json::number(ibm.to_double())
          None => ()
        }
        m["joints"] = int32_array(sk.joints)
        @json.Json::object(m)
      }),
    )
  }
  if gltf.animations.length() > 0 {
    obj["animations"] = @json.Json::array(
      gltf.animations.map(fn(an) {
        let m : Map[String, @json.Json] = Map([])
        match an.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        m["channels"] = @json.Json::array(
          an.channels.map(fn(c) {
            let cm : Map[String, @json.Json] = Map([])
            cm["sampler"] = @json.Json::number(c.sampler.to_double())
            let tm : Map[String, @json.Json] = Map([])
            match c.target_node {
              Some(tn) => tm["node"] = @json.Json::number(tn.to_double())
              None => ()
            }
            tm["path"] = @json.Json::string(c.target_path)
            cm["target"] = @json.Json::object(tm)
            @json.Json::object(cm)
          }),
        )
        m["samplers"] = @json.Json::array(
          an.samplers.map(fn(s) {
            let sm : Map[String, @json.Json] = Map([])
            sm["input"] = @json.Json::number(s.input.to_double())
            sm["output"] = @json.Json::number(s.output.to_double())
            sm["interpolation"] = @json.Json::string(s.interpolation)
            @json.Json::object(sm)
          }),
        )
        @json.Json::object(m)
      }),
    )
  }
  if gltf.buffer_views.length() > 0 {
    obj["bufferViews"] = @json.Json::array(
      gltf.buffer_views.map(fn(bv) {
        let m : Map[String, @json.Json] = Map([])
        m["buffer"] = @json.Json::number(bv.buffer.to_double())
        m["byteOffset"] = @json.Json::number(bv.byte_offset.to_double())
        m["byteLength"] = @json.Json::number(bv.byte_length.to_double())
        match bv.byte_stride {
          Some(st) => m["byteStride"] = @json.Json::number(st.to_double())
          None => ()
        }
        @json.Json::object(m)
      }),
    )
  }
  if gltf.accessors.length() > 0 {
    obj["accessors"] = @json.Json::array(
      gltf.accessors.map(fn(acc) {
        let m : Map[String, @json.Json] = Map([])
        match acc.buffer_view {
          Some(bv) => m["bufferView"] = @json.Json::number(bv.to_double())
          None => ()
        }
        m["byteOffset"] = @json.Json::number(acc.byte_offset.to_double())
        m["componentType"] = @json.Json::number(acc.component_type.to_double())
        m["count"] = @json.Json::number(acc.count.to_double())
        m["type"] = @json.Json::string(acc.accessor_type)
        @json.Json::object(m)
      }),
    )
  }
  if gltf.images.length() > 0 {
    obj["images"] = @json.Json::array(
      gltf.images.map(fn(img) {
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
  let bin = if gltf.buffers.length() > 0 { gltf.buffers[0] } else { b"" }
  if gltf.buffers.length() > 0 {
    let buffers_json : Array[@json.Json] = []
    for i = 0; i < gltf.buffers.length(); i = i + 1 {
      let buf = gltf.buffers[i]
      let bm : Map[String, @json.Json] = Map([])
      bm["byteLength"] = @json.Json::number(buf.length().to_double())
      if i > 0 && buf.length() > 0 {
        bm["uri"] = @json.Json::string(
          "data:application/octet-stream;base64," + @base64.encode(buf),
        )
      }
      buffers_json.push(@json.Json::object(bm))
    }
    obj["buffers"] = @json.Json::array(buffers_json)
  }
  let json_str = @moonjson.dumps(@json.Json::object(obj))
  let json_raw = @utf8.encode(json_str)
  let json_pad = (4 - json_raw.length() % 4) % 4
  let json_chunk_len = json_raw.length() + json_pad
  let bin_pad = (4 - bin.length() % 4) % 4
  let bin_chunk_len = bin.length() + bin_pad
  let total_len = 12 +
    8 +
    json_chunk_len +
    (if bin.length() > 0 { 8 + bin_chunk_len } else { 0 })
  let out = Buffer()
  @fixed.write_u32(out, glb_magic, order=@fixed.Order::Little)
  @fixed.write_u32(out, 2U, order=@fixed.Order::Little)
  @fixed.write_u32(
    out,
    total_len.reinterpret_as_uint(),
    order=@fixed.Order::Little,
  )
  @fixed.write_u32(
    out,
    json_chunk_len.reinterpret_as_uint(),
    order=@fixed.Order::Little,
  )
  @fixed.write_u32(out, chunk_json, order=@fixed.Order::Little)
  out.write_bytesview(json_raw[:])
  for _i = 0; _i < json_pad; _i = _i + 1 {
    out.write_byte(b'\x20')
  }
  if bin.length() > 0 {
    @fixed.write_u32(
      out,
      bin_chunk_len.reinterpret_as_uint(),
      order=@fixed.Order::Little,
    )
    @fixed.write_u32(out, chunk_bin, order=@fixed.Order::Little)
    out.write_bytesview(bin[:])
    for _i = 0; _i < bin_pad; _i = _i + 1 {
      out.write_byte(b'\x00')
    }
  }
  out.to_bytes()
}
