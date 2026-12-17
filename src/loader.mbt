///|
/// Decode a `data:` URI carrying a base64 payload into its media type and bytes.
///
/// Only `;base64` data URIs are accepted; other encodings raise
/// `InvalidDataUri`.
pub fn parse_data_uri(uri : String) -> (String, Bytes) raise GltfError {
  if !uri.has_prefix("data:") {
    raise InvalidDataUri("missing data: prefix")
  }
  let rest = uri[5:]
  let mut comma_idx : Int32? = None
  for i = 0; i < rest.length(); i = i + 1 {
    if rest[i] == ',' {
      comma_idx = Some(i)
      break
    }
  }
  let split = match comma_idx {
    Some(idx) => idx
    None => raise InvalidDataUri("missing comma separator")
  }
  let meta = rest[:split].to_owned()
  let payload = rest[split + 1:]
  if !meta.has_suffix(";base64") {
    raise InvalidDataUri("only ;base64 data URIs are supported")
  }
  let mime = meta[:meta.length() - 7].to_owned()
  let decoded = @base64.decode(payload) catch {
    _ => raise InvalidDataUri("invalid base64 payload")
  }
  (mime, decoded)
}

///|
/// Decode the raster image stored in `images[image_index]`.
///
/// The payload is taken from the image's `data:` URI or, when the URI is
/// absent, from the bufferView it names, and then decoded through the raster
/// decoder. External file URIs and out-of-range indices raise `InvalidImage`.
pub fn decode_image(
  gltf : Gltf,
  image_index : Int32,
) -> @raster.Image raise GltfError {
  if image_index < 0 || image_index >= gltf.images.length() {
    raise InvalidImage("image index out of range")
  }
  let img = gltf.images[image_index]
  let raw_bytes : Bytes = match img.uri {
    Some(u) => parse_data_uri(u).1
    None =>
      match img.buffer_view {
        Some(bv_idx) => {
          if bv_idx < 0 || bv_idx >= gltf.buffer_views.length() {
            raise InvalidImage("bufferView index out of range")
          }
          let bv = gltf.buffer_views[bv_idx]
          if bv.buffer < 0 || bv.buffer >= gltf.buffers.length() {
            raise InvalidImage("buffer index out of range")
          }
          let buf = gltf.buffers[bv.buffer]
          if bv.byte_offset < 0 ||
            bv.byte_length < 0 ||
            bv.byte_offset > buf.length() - bv.byte_length {
            raise InvalidImage("image bufferView out of bounds")
          }
          buf[bv.byte_offset:bv.byte_offset + bv.byte_length].to_owned()
        }
        None => raise InvalidImage("image has neither uri nor bufferView")
      }
  }
  @moonimage.decode(raw_bytes[:]) catch {
    _ => raise InvalidImage("raster image decode failed")
  }
}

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
/// Parse the JSON text of a glTF 2.0 asset.
///
/// `bin_chunk` supplies the binary payload for a buffer with no `uri`; it is
/// what `load_glb` passes for the GLB BIN chunk. Buffers with a base64 `data:`
/// URI are decoded inline.
pub fn load_json(
  json_text : String,
  bin_chunk? : Bytes,
) -> Gltf raise GltfError {
  let root = @moonjson.loads(json_text[:], @moonjson.strict) catch {
    _ => raise MalformedJson("invalid glTF JSON")
  }
  let asset_obj = @moonjson.get_object(root, "asset")
  let version = match asset_obj {
    Some(obj) =>
      match obj.get("version") {
        Some(v) => @moonjson.as_string(v).unwrap_or("2.0")
        None => "2.0"
      }
    None => "2.0"
  }
  let generator = match asset_obj {
    Some(obj) =>
      match obj.get("generator") {
        Some(g) => @moonjson.as_string(g)
        None => None
      }
    None => None
  }
  let asset : Asset = { version, generator, }
  let scene = @moonjson.get_int(root, "scene")

  let scenes : Array[Scene] = []
  match @moonjson.get_array(root, "scenes") {
    Some(xs) =>
      for x in xs {
        scenes.push({
          name: @moonjson.get_string(x, "name"),
          nodes: json_int_array(@moonjson.get_array(x, "nodes")),
        })
      }
    None => ()
  }

  let nodes : Array[Node] = []
  match @moonjson.get_array(root, "nodes") {
    Some(xs) =>
      for x in xs {
        nodes.push({
          name: @moonjson.get_string(x, "name"),
          mesh: @moonjson.get_int(x, "mesh"),
          skin: @moonjson.get_int(x, "skin"),
          children: json_int_array(@moonjson.get_array(x, "children")),
          translation: json_double_array(
            @moonjson.get_array(x, "translation"),
            [0.0, 0.0, 0.0],
          ),
          rotation: json_double_array(@moonjson.get_array(x, "rotation"), [
            0.0, 0.0, 0.0, 1.0,
          ]),
          scale: json_double_array(@moonjson.get_array(x, "scale"), [
            1.0, 1.0, 1.0,
          ]),
        })
      }
    None => ()
  }

  let meshes : Array[Mesh] = []
  match @moonjson.get_array(root, "meshes") {
    Some(xs) =>
      for m in xs {
        let prims : Array[Primitive] = []
        match @moonjson.get_array(m, "primitives") {
          Some(ps) =>
            for p in ps {
              let attrs : Map[String, Int32] = Map([])
              match @moonjson.get_object(p, "attributes") {
                Some(obj) =>
                  for k, v in obj {
                    match @moonjson.as_int(v) {
                      Some(idx) => attrs[k] = idx
                      None => ()
                    }
                  }
                None => ()
              }
              prims.push({
                attributes: attrs,
                indices: @moonjson.get_int(p, "indices"),
                material: @moonjson.get_int(p, "material"),
                mode: @moonjson.get_int(p, "mode").unwrap_or(4),
              })
            }
          None => ()
        }
        meshes.push({
          name: @moonjson.get_string(m, "name"),
          primitives: prims,
        })
      }
    None => ()
  }

  let materials : Array[Material] = []
  match @moonjson.get_array(root, "materials") {
    Some(xs) =>
      for m in xs {
        let pbr = match @moonjson.get_object(m, "pbrMetallicRoughness") {
          Some(obj) => {
            let bcf = match obj.get("baseColorFactor") {
              Some(v) =>
                json_double_array(@moonjson.as_array(v), [1.0, 1.0, 1.0, 1.0])
              None => [1.0, 1.0, 1.0, 1.0]
            }
            let mf = match obj.get("metallicFactor") {
              Some(v) => clamped_unit(v)
              None => 1.0
            }
            let rf = match obj.get("roughnessFactor") {
              Some(v) => clamped_unit(v)
              None => 1.0
            }
            let bct = match obj.get("baseColorTexture") {
              Some(v) => @moonjson.get_int(v, "index")
              None => None
            }
            {
              base_color_factor: bcf,
              metallic_factor: mf,
              roughness_factor: rf,
              base_color_texture: bct,
            }
          }
          None =>
            {
              base_color_factor: [1.0, 1.0, 1.0, 1.0],
              metallic_factor: 1.0,
              roughness_factor: 1.0,
              base_color_texture: None,
            }
        }
        materials.push({
          name: @moonjson.get_string(m, "name"),
          pbr,
          double_sided: @moonjson.get_bool(m, "doubleSided").unwrap_or(false),
        })
      }
    None => ()
  }

  let skins : Array[Skin] = []
  match @moonjson.get_array(root, "skins") {
    Some(xs) =>
      for s in xs {
        skins.push({
          name: @moonjson.get_string(s, "name"),
          inverse_bind_matrices: @moonjson.get_int(s, "inverseBindMatrices"),
          joints: json_int_array(@moonjson.get_array(s, "joints")),
        })
      }
    None => ()
  }

  let animations : Array[AnimationClip] = []
  match @moonjson.get_array(root, "animations") {
    Some(xs) =>
      for a in xs {
        let channels : Array[AnimationChannel] = []
        match @moonjson.get_array(a, "channels") {
          Some(cs) =>
            for c in cs {
              let (target_node, target_path) = match
                @moonjson.get_object(c, "target") {
                Some(t) => {
                  let tn = match t.get("node") {
                    Some(v) => @moonjson.as_int(v)
                    None => None
                  }
                  let tp = match t.get("path") {
                    Some(v) => @moonjson.as_string(v).unwrap_or("translation")
                    None => "translation"
                  }
                  (tn, tp)
                }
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
        let samplers : Array[AnimationSampler] = []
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
        animations.push({
          name: @moonjson.get_string(a, "name"),
          channels,
          samplers,
        })
      }
    None => ()
  }

  let buffer_views : Array[BufferView] = []
  match @moonjson.get_array(root, "bufferViews") {
    Some(xs) =>
      for bv in xs {
        buffer_views.push({
          buffer: @moonjson.get_int(bv, "buffer").unwrap_or(0),
          byte_offset: @moonjson.get_int(bv, "byteOffset").unwrap_or(0),
          byte_length: @moonjson.get_int(bv, "byteLength").unwrap_or(0),
          byte_stride: @moonjson.get_int(bv, "byteStride"),
        })
      }
    None => ()
  }

  let accessors : Array[Accessor] = []
  match @moonjson.get_array(root, "accessors") {
    Some(xs) =>
      for acc in xs {
        accessors.push({
          buffer_view: @moonjson.get_int(acc, "bufferView"),
          byte_offset: @moonjson.get_int(acc, "byteOffset").unwrap_or(0),
          component_type: @moonjson.get_int(acc, "componentType").unwrap_or(
            5126,
          ),
          count: @moonjson.get_int(acc, "count").unwrap_or(0),
          accessor_type: @moonjson.get_string(acc, "type").unwrap_or("SCALAR"),
        })
      }
    None => ()
  }

  let images : Array[GltfImage] = []
  match @moonjson.get_array(root, "images") {
    Some(xs) =>
      for img in xs {
        images.push({
          name: @moonjson.get_string(img, "name"),
          uri: @moonjson.get_string(img, "uri"),
          mime_type: @moonjson.get_string(img, "mimeType"),
          buffer_view: @moonjson.get_int(img, "bufferView"),
        })
      }
    None => ()
  }

  let buffers : Array[Bytes] = []
  match @moonjson.get_array(root, "buffers") {
    Some(xs) =>
      for i = 0; i < xs.length(); i = i + 1 {
        let b = xs[i]
        match @moonjson.get_string(b, "uri") {
          Some(uri) => buffers.push(parse_data_uri(uri).1)
          None =>
            if i == 0 {
              match bin_chunk {
                Some(chunk) => {
                  let declared = @moonjson.get_int(b, "byteLength").unwrap_or(
                    chunk.length(),
                  )
                  if declared >= 0 && declared <= chunk.length() {
                    buffers.push(chunk[:declared].to_owned())
                  } else {
                    buffers.push(chunk)
                  }
                }
                None => buffers.push(b"")
              }
            } else {
              buffers.push(b"")
            }
        }
      }
    None => ()
  }

  {
    asset,
    scene,
    scenes,
    nodes,
    meshes,
    materials,
    skins,
    animations,
    buffer_views,
    accessors,
    images,
    buffers,
  }
}

///|
let glb_magic : UInt32 = 0x46546C67U

///|
let chunk_json : UInt32 = 0x4E4F534AU

///|
let chunk_bin : UInt32 = 0x004E4942U

///|
/// Parse a GLB v2 binary container.
///
/// The 12-byte header must carry the `glTF` magic, version 2 and a total length
/// within the input. The JSON chunk is decoded as glTF JSON; the optional BIN
/// chunk becomes buffer 0 when no `uri` is given.
pub fn load_glb(bs : BytesView) -> Gltf raise GltfError {
  if bs.length() < 20 {
    raise Truncated("GLB header truncated")
  }
  let magic = @fixed.read_u32(bs, at=0, order=@fixed.Order::Little).unwrap_or(
    0U,
  )
  if magic != glb_magic {
    raise InvalidMagic(magic)
  }
  let version = @fixed.read_u32(bs, at=4, order=@fixed.Order::Little).unwrap_or(
    0U,
  )
  if version != 2U {
    raise UnsupportedVersion(version)
  }
  let total_len = @fixed.read_u32(bs, at=8, order=@fixed.Order::Little)
    .unwrap_or(0U)
    .reinterpret_as_int()
  if total_len > bs.length() || total_len < 20 {
    raise Truncated("GLB length exceeds input")
  }
  let json_len = @fixed.read_u32(bs, at=12, order=@fixed.Order::Little)
    .unwrap_or(0U)
    .reinterpret_as_int()
  let json_type = @fixed.read_u32(bs, at=16, order=@fixed.Order::Little).unwrap_or(
    0U,
  )
  if json_type != chunk_json || json_len < 0 || 20 > total_len - json_len {
    raise Truncated("invalid JSON chunk")
  }
  let json_text = @utf8.decode(bs[20:20 + json_len]) catch {
    _ => raise MalformedJson("invalid UTF-8 in GLB JSON chunk")
  }
  let mut pos = 20 + json_len
  let mut bin_chunk : Bytes? = None
  if pos + 8 <= total_len {
    let bin_len = @fixed.read_u32(bs, at=pos, order=@fixed.Order::Little)
      .unwrap_or(0U)
      .reinterpret_as_int()
    let bin_type = @fixed.read_u32(bs, at=pos + 4, order=@fixed.Order::Little).unwrap_or(
      0U,
    )
    pos = pos + 8
    if bin_type == chunk_bin {
      if bin_len < 0 || bin_len > total_len - pos {
        raise Truncated("GLB BIN chunk exceeds container")
      }
      bin_chunk = Some(bs[pos:pos + bin_len].to_owned())
    }
  }
  load_json(json_text, bin_chunk?)
}
