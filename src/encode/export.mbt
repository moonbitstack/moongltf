///|
fn encode_document_json(gltf : @spec.Gltf, embed_all : Bool) -> @json.Json {
  let obj : Map[String, @json.Json] = Map([])
  let asset_map : Map[String, @json.Json] = Map([])
  asset_map["version"] = @json.Json::string(gltf.asset.version)
  match gltf.asset.generator {
    Some(g) => asset_map["generator"] = @json.Json::string(g)
    None => ()
  }
  match gltf.asset.copyright {
    Some(c) => asset_map["copyright"] = @json.Json::string(c)
    None => ()
  }
  match gltf.asset.min_version {
    Some(mv) => asset_map["minVersion"] = @json.Json::string(mv)
    None => ()
  }
  obj["asset"] = @json.Json::object(asset_map)
  match gltf.scene {
    Some(s) => obj["scene"] = @json.Json::number(s.to_double())
    None => ()
  }
  if gltf.extensions_used.length() > 0 {
    obj["extensionsUsed"] = @json.Json::array(
      gltf.extensions_used.map(fn(s) { @json.Json::string(s) }),
    )
  }
  if gltf.extensions_required.length() > 0 {
    obj["extensionsRequired"] = @json.Json::array(
      gltf.extensions_required.map(fn(s) { @json.Json::string(s) }),
    )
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
        match s.extras {
          Some(ex) => m["extras"] = ex
          None => ()
        }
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
        match n.camera {
          Some(cm) => m["camera"] = @json.Json::number(cm.to_double())
          None => ()
        }
        if n.children.length() > 0 {
          m["children"] = int32_array(n.children)
        }
        match n.matrix {
          Some(mx) if mx.length() == 16 => m["matrix"] = number_array(mx)
          _ => {
            m["translation"] = number_array(n.translation)
            m["rotation"] = number_array(n.rotation)
            m["scale"] = number_array(n.scale)
          }
        }
        if n.weights.length() > 0 {
          m["weights"] = number_array(n.weights)
        }
        if n.raw_extensions.length() > 0 {
          m["extensions"] = @json.Json::object(n.raw_extensions)
        }
        match n.extras {
          Some(ex) => m["extras"] = ex
          None => ()
        }
        @json.Json::object(m)
      }),
    )
  }
  if gltf.cameras.length() > 0 {
    obj["cameras"] = @json.Json::array(
      gltf.cameras.map(fn(cam) {
        let m : Map[String, @json.Json] = Map([])
        match cam.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        match cam.kind {
          @spec.Perspective(p) => {
            m["type"] = @json.Json::string("perspective")
            let pm : Map[String, @json.Json] = Map([])
            pm["yfov"] = @json.Json::number(p.yfov)
            pm["znear"] = @json.Json::number(p.znear)
            match p.aspect_ratio {
              Some(ar) => pm["aspectRatio"] = @json.Json::number(ar)
              None => ()
            }
            match p.zfar {
              Some(zf) => pm["zfar"] = @json.Json::number(zf)
              None => ()
            }
            m["perspective"] = @json.Json::object(pm)
          }
          @spec.Orthographic(o) => {
            m["type"] = @json.Json::string("orthographic")
            let om : Map[String, @json.Json] = Map([])
            om["xmag"] = @json.Json::number(o.xmag)
            om["ymag"] = @json.Json::number(o.ymag)
            om["zfar"] = @json.Json::number(o.zfar)
            om["znear"] = @json.Json::number(o.znear)
            m["orthographic"] = @json.Json::object(om)
          }
        }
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
        if mesh.weights.length() > 0 {
          m["weights"] = number_array(mesh.weights)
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
            if p.targets.length() > 0 {
              pm["targets"] = @json.Json::array(
                p.targets.map(fn(t) {
                  let tm : Map[String, @json.Json] = Map([])
                  for tk, tv in t.attributes {
                    tm[tk] = @json.Json::number(tv.to_double())
                  }
                  @json.Json::object(tm)
                }),
              )
            }
            match p.extras {
              Some(ex) => pm["extras"] = ex
              None => ()
            }
            @json.Json::object(pm)
          }),
        )
        match mesh.extras {
          Some(ex) => m["extras"] = ex
          None => ()
        }
        @json.Json::object(m)
      }),
    )
  }
  if gltf.materials.length() > 0 {
    obj["materials"] = @json.Json::array(
      gltf.materials.map(encode_material_json),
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
        match sk.skeleton {
          Some(skn) => m["skeleton"] = @json.Json::number(skn.to_double())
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
  if gltf.samplers.length() > 0 {
    obj["samplers"] = @json.Json::array(
      gltf.samplers.map(fn(sp) {
        let m : Map[String, @json.Json] = Map([])
        match sp.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        match sp.mag_filter {
          Some(v) => m["magFilter"] = @json.Json::number(v.to_double())
          None => ()
        }
        match sp.min_filter {
          Some(v) => m["minFilter"] = @json.Json::number(v.to_double())
          None => ()
        }
        m["wrapS"] = @json.Json::number(sp.wrap_s.to_double())
        m["wrapT"] = @json.Json::number(sp.wrap_t.to_double())
        @json.Json::object(m)
      }),
    )
  }
  if gltf.textures.length() > 0 {
    obj["textures"] = @json.Json::array(
      gltf.textures.map(fn(tx) {
        let m : Map[String, @json.Json] = Map([])
        match tx.name {
          Some(nm) => m["name"] = @json.Json::string(nm)
          None => ()
        }
        match tx.sampler {
          Some(v) => m["sampler"] = @json.Json::number(v.to_double())
          None => ()
        }
        match tx.source {
          Some(v) => m["source"] = @json.Json::number(v.to_double())
          None => ()
        }
        match tx.basisu {
          Some(b) => {
            let be : Map[String, @json.Json] = Map([])
            be["source"] = @json.Json::number(b.source.to_double())
            let ex : Map[String, @json.Json] = Map([])
            ex["KHR_texture_basisu"] = @json.Json::object(be)
            m["extensions"] = @json.Json::object(ex)
          }
          None => ()
        }
        @json.Json::object(m)
      }),
    )
  }
  if gltf.buffer_views.length() > 0 {
    obj["bufferViews"] = encode_buffer_views_json(gltf.buffer_views)
  }
  if gltf.accessors.length() > 0 {
    obj["accessors"] = encode_accessors_json(gltf.accessors)
  }
  if gltf.images.length() > 0 {
    obj["images"] = encode_images_json(gltf.images)
  }
  if gltf.buffers.length() > 0 {
    let buffers_json : Array[@json.Json] = []
    for i = 0; i < gltf.buffers.length(); i = i + 1 {
      let buf = gltf.buffers[i]
      let bm : Map[String, @json.Json] = Map([])
      bm["byteLength"] = @json.Json::number(buf.length().to_double())
      if (embed_all || i > 0) && buf.length() > 0 {
        bm["uri"] = @json.Json::string(
          "data:application/octet-stream;base64," + @base64.encode(buf),
        )
      }
      buffers_json.push(@json.Json::object(bm))
    }
    obj["buffers"] = @json.Json::array(buffers_json)
  }
  if gltf.raw_extensions.length() > 0 {
    obj["extensions"] = @json.Json::object(gltf.raw_extensions)
  }
  match gltf.extras {
    Some(ex) => obj["extras"] = ex
    None => ()
  }
  @json.Json::object(obj)
}

///|
/// Encode a document as a standalone `.gltf` JSON string (with embedded data URIs).
pub fn encode_json(gltf : @spec.Gltf, indent~ : Int32 = 0) -> String {
  @moonjson.dumps(encode_document_json(gltf, true), indent~)
}

///|
/// Encode a parsed document as a GLB v2 binary container.
pub fn encode_glb(gltf : @spec.Gltf) -> Bytes {
  let json_str = @moonjson.dumps(encode_document_json(gltf, false))
  let json_raw = @utf8.encode(json_str)
  let json_pad = (4 - json_raw.length() % 4) % 4
  let json_chunk_len = json_raw.length() + json_pad
  let bin = if gltf.buffers.length() > 0 { gltf.buffers[0] } else { b"" }
  let bin_pad = (4 - bin.length() % 4) % 4
  let bin_chunk_len = bin.length() + bin_pad
  let total_len = 12 +
    8 +
    json_chunk_len +
    (if bin.length() > 0 { 8 + bin_chunk_len } else { 0 })
  let out = Buffer()
  @fixed.write_u32(out, 0x46546C67U, order=@fixed.Order::Little)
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
  @fixed.write_u32(out, 0x4E4F534AU, order=@fixed.Order::Little)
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
    @fixed.write_u32(out, 0x004E4942U, order=@fixed.Order::Little)
    out.write_bytesview(bin[:])
    for _i = 0; _i < bin_pad; _i = _i + 1 {
      out.write_byte(b'\x00')
    }
  }
  out.to_bytes()
}
