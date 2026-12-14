///|
#derive(Eq, Debug)
pub(all) suberror GltfError {
  InvalidMagic(UInt32)
  UnsupportedVersion(UInt32)
  Truncated(String)
  MalformedJson(String)
  InvalidDataUri(String)
  InvalidAccessor(String)
  InvalidImage(String)
}

///|
#derive(Eq, Debug)
pub(all) struct Asset {
  version : String
  generator : String?
}

///|
#derive(Eq, Debug)
pub(all) struct Scene {
  name : String?
  nodes : Array[Int32]
}

///|
#derive(Eq, Debug)
pub(all) struct Node {
  name : String?
  mesh : Int32?
  skin : Int32?
  children : Array[Int32]
  translation : Array[Double]
  rotation : Array[Double]
  scale : Array[Double]
}

///|
#derive(Eq, Debug)
pub(all) struct Primitive {
  attributes : Map[String, Int32]
  indices : Int32?
  material : Int32?
  mode : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct Mesh {
  name : String?
  primitives : Array[Primitive]
}

///|
#derive(Eq, Debug)
pub(all) struct PbrMetallicRoughness {
  base_color_factor : Array[Double]
  metallic_factor : Double
  roughness_factor : Double
  base_color_texture : Int32?
}

///|
#derive(Eq, Debug)
pub(all) struct Material {
  name : String?
  pbr : PbrMetallicRoughness
  double_sided : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct Skin {
  name : String?
  inverse_bind_matrices : Int32?
  joints : Array[Int32]
}

///|
#derive(Eq, Debug)
pub(all) struct AnimationChannel {
  sampler : Int32
  target_node : Int32?
  target_path : String
}

///|
#derive(Eq, Debug)
pub(all) struct AnimationSampler {
  input : Int32
  output : Int32
  interpolation : String
}

///|
#derive(Eq, Debug)
pub(all) struct AnimationClip {
  name : String?
  channels : Array[AnimationChannel]
  samplers : Array[AnimationSampler]
}

///|
#derive(Eq, Debug)
pub(all) struct BufferView {
  buffer : Int32
  byte_offset : Int32
  byte_length : Int32
  byte_stride : Int32?
}

///|
#derive(Eq, Debug)
pub(all) struct Accessor {
  buffer_view : Int32?
  byte_offset : Int32
  component_type : Int32
  count : Int32
  accessor_type : String
}

///|
#derive(Eq, Debug)
pub(all) struct GltfImage {
  name : String?
  uri : String?
  mime_type : String?
  buffer_view : Int32?
}

///|
#derive(Eq, Debug)
pub(all) struct Gltf {
  asset : Asset
  scene : Int32?
  scenes : Array[Scene]
  nodes : Array[Node]
  meshes : Array[Mesh]
  materials : Array[Material]
  skins : Array[Skin]
  animations : Array[AnimationClip]
  buffer_views : Array[BufferView]
  accessors : Array[Accessor]
  images : Array[GltfImage]
  buffers : Array[Bytes]
}

///|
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
            bv.byte_offset + bv.byte_length > buf.length() {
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
pub fn load_json(
  json_text : String,
  bin_chunk~ : Bytes? = None,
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
              Some(v) =>
                @moonmath.clamp01(
                  Float::from_double(@moonjson.as_double(v).unwrap_or(1.0)),
                ).to_double()
              None => 1.0
            }
            let rf = match obj.get("roughnessFactor") {
              Some(v) =>
                @moonmath.clamp01(
                  Float::from_double(@moonjson.as_double(v).unwrap_or(1.0)),
                ).to_double()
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
                Some(chunk) => buffers.push(chunk)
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
  if json_type != chunk_json || 20 + json_len > total_len {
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
    if bin_type == chunk_bin && pos + bin_len <= total_len {
      bin_chunk = Some(bs[pos:pos + bin_len].to_owned())
    }
  }
  load_json(json_text, bin_chunk~)
}

///|
fn num_components(accessor_type : String) -> Int32 {
  match accessor_type {
    "SCALAR" => 1
    "VEC2" => 2
    "VEC3" => 3
    "VEC4" => 4
    "MAT2" => 4
    "MAT3" => 9
    "MAT4" => 16
    _ => 1
  }
}

///|
fn component_size(component_type : Int32) -> Int32 {
  match component_type {
    5120 | 5121 => 1
    5122 | 5123 => 2
    5125 | 5126 => 4
    _ => 4
  }
}

///|
pub fn read_accessor_f32(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[Float] raise GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  let bv_idx = match acc.buffer_view {
    Some(i) => i
    None => raise InvalidAccessor("missing bufferView")
  }
  if bv_idx < 0 || bv_idx >= gltf.buffer_views.length() {
    raise InvalidAccessor("bufferView index out of range")
  }
  let bv = gltf.buffer_views[bv_idx]
  if bv.buffer < 0 || bv.buffer >= gltf.buffers.length() {
    raise InvalidAccessor("buffer index out of range")
  }
  let buf = gltf.buffers[bv.buffer]
  let comps = num_components(acc.accessor_type)
  let comp_sz = component_size(acc.component_type)
  let elem_bytes = comps * comp_sz
  let stride = bv.byte_stride.unwrap_or(elem_bytes)
  let base = bv.byte_offset + acc.byte_offset
  let out : Array[Float] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = base + i * stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      if off + 4 > buf.length() {
        raise InvalidAccessor("accessor read out of bounds")
      }
      match @fixed.read_f32(buf[:], at=off, order=@fixed.Order::Little) {
        Some(v) => out.push(v)
        None => raise InvalidAccessor("failed to read f32")
      }
    }
  }
  out
}

///|
pub fn read_accessor_u16(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[Int32] raise GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  let bv_idx = match acc.buffer_view {
    Some(i) => i
    None => raise InvalidAccessor("missing bufferView")
  }
  let bv = gltf.buffer_views[bv_idx]
  let buf = gltf.buffers[bv.buffer]
  let comps = num_components(acc.accessor_type)
  let stride = bv.byte_stride.unwrap_or(comps * 2)
  let base = bv.byte_offset + acc.byte_offset
  let out : Array[Int32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = base + i * stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * 2
      if off + 2 > buf.length() {
        raise InvalidAccessor("u16 accessor out of bounds")
      }
      match @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little) {
        Some(v) => out.push(v)
        None => raise InvalidAccessor("failed to read u16")
      }
    }
  }
  out
}

///|
pub fn read_accessor_u32(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[UInt32] raise GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  let bv_idx = match acc.buffer_view {
    Some(i) => i
    None => raise InvalidAccessor("missing bufferView")
  }
  let bv = gltf.buffer_views[bv_idx]
  let buf = gltf.buffers[bv.buffer]
  let comps = num_components(acc.accessor_type)
  let stride = bv.byte_stride.unwrap_or(comps * 4)
  let base = bv.byte_offset + acc.byte_offset
  let out : Array[UInt32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = base + i * stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * 4
      if off + 4 > buf.length() {
        raise InvalidAccessor("u32 accessor out of bounds")
      }
      match @fixed.read_u32(buf[:], at=off, order=@fixed.Order::Little) {
        Some(v) => out.push(v)
        None => raise InvalidAccessor("failed to read u32")
      }
    }
  }
  out
}

///|
pub fn mesh_bounds(
  gltf : Gltf,
  mesh_index : Int32,
) -> @moonmath.Aabb3 raise GltfError {
  if mesh_index < 0 || mesh_index >= gltf.meshes.length() {
    raise InvalidAccessor("mesh index out of range")
  }
  let mesh = gltf.meshes[mesh_index]
  let mut has_any = false
  let mut min_x : Float = 0.0
  let mut min_y : Float = 0.0
  let mut min_z : Float = 0.0
  let mut max_x : Float = 0.0
  let mut max_y : Float = 0.0
  let mut max_z : Float = 0.0
  for prim in mesh.primitives {
    match prim.attributes.get("POSITION") {
      Some(acc_idx) => {
        let xs = read_accessor_f32(gltf, acc_idx)
        let mut i = 0
        while i + 2 < xs.length() {
          let x = xs[i]
          let y = xs[i + 1]
          let z = xs[i + 2]
          if !has_any {
            min_x = x
            min_y = y
            min_z = z
            max_x = x
            max_y = y
            max_z = z
            has_any = true
          } else {
            if x < min_x {
              min_x = x
            }
            if y < min_y {
              min_y = y
            }
            if z < min_z {
              min_z = z
            }
            if x > max_x {
              max_x = x
            }
            if y > max_y {
              max_y = y
            }
            if z > max_z {
              max_z = z
            }
          }
          i = i + 3
        }
      }
      None => ()
    }
  }
  @moonmath.Aabb3::new(
    @moonmath.Vec3::new(min_x, min_y, min_z),
    @moonmath.Vec3::new(max_x, max_y, max_z),
  )
}

///|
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
        m["nodes"] = @json.Json::array(
          s.nodes.map(fn(n) { @json.Json::number(n.to_double()) }),
        )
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
          m["children"] = @json.Json::array(
            n.children.map(fn(c) { @json.Json::number(c.to_double()) }),
          )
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
        pbr["baseColorFactor"] = @json.Json::array(
          mat.pbr.base_color_factor.map(fn(d) { @json.Json::number(d) }),
        )
        pbr["metallicFactor"] = @json.Json::number(mat.pbr.metallic_factor)
        pbr["roughnessFactor"] = @json.Json::number(mat.pbr.roughness_factor)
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
        m["joints"] = @json.Json::array(
          sk.joints.map(fn(j) { @json.Json::number(j.to_double()) }),
        )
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
  let bin = if gltf.buffers.length() > 0 { gltf.buffers[0] } else { b"" }
  if gltf.buffers.length() > 0 {
    let bm : Map[String, @json.Json] = Map([])
    bm["byteLength"] = @json.Json::number(bin.length().to_double())
    obj["buffers"] = @json.Json::array([@json.Json::object(bm)])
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

///|
pub fn sample_triangle_glb() -> Bytes {
  let bin_buf = Buffer()
  let verts : Array[Float] = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0]
  for v in verts {
    @fixed.write_f32(bin_buf, v, order=@fixed.Order::Little)
  }
  @fixed.write_u16(bin_buf, 0, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 1, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 2, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 0, order=@fixed.Order::Little)
  let bin = bin_buf.to_bytes()
  let gltf : Gltf = {
    asset: { version: "2.0", generator: Some("moongltf"), },
    scene: Some(0),
    scenes: [{ name: Some("Main"), nodes: [0], }],
    nodes: [
      {
        name: Some("Triangle"),
        mesh: Some(0),
        skin: Some(0),
        children: [],
        translation: [0.0, 0.0, 0.0],
        rotation: [0.0, 0.0, 0.0, 1.0],
        scale: [1.0, 1.0, 1.0],
      },
    ],
    meshes: [
      {
        name: Some("TriMesh"),
        primitives: [
          {
            attributes: Map([("POSITION", 0)]),
            indices: Some(1),
            material: Some(0),
            mode: 4,
          },
        ],
      },
    ],
    materials: [
      {
        name: Some("Mat0"),
        pbr: {
          base_color_factor: [1.0, 0.5, 0.25, 1.0],
          metallic_factor: 0.25,
          roughness_factor: 0.75,
          base_color_texture: None,
        },
        double_sided: true,
      },
    ],
    skins: [{ name: Some("Skin0"), inverse_bind_matrices: None, joints: [0], }],
    animations: [
      {
        name: Some("Spin"),
        channels: [
          { sampler: 0, target_node: Some(0), target_path: "rotation", },
        ],
        samplers: [{ input: 0, output: 0, interpolation: "LINEAR", }],
      },
    ],
    buffer_views: [
      { buffer: 0, byte_offset: 0, byte_length: 36, byte_stride: None, },
      { buffer: 0, byte_offset: 36, byte_length: 6, byte_stride: None, },
    ],
    accessors: [
      {
        buffer_view: Some(0),
        byte_offset: 0,
        component_type: 5126,
        count: 3,
        accessor_type: "VEC3",
      },
      {
        buffer_view: Some(1),
        byte_offset: 0,
        component_type: 5123,
        count: 3,
        accessor_type: "SCALAR",
      },
    ],
    images: [],
    buffers: [bin],
  }
  encode_glb(gltf)
}
