///|
pub let glb_magic : UInt32 = 0x46546C67U

///|
pub let chunk_json : UInt32 = 0x4E4F534AU

///|
pub let chunk_bin : UInt32 = 0x004E4942U

///|
/// Parse a GLB v2 binary container with streaming `Limits` budget enforcement.
pub fn load_glb(
  bs : BytesView,
  resolver~ : &@spec.BufferResolver = @spec.DataUriResolver::new(),
  limits~ : @spec.Limits = @spec.limits,
  codecs~ : Array[&@spec.ExtensionCodec] = [],
  strict~ : Bool = false,
) -> @spec.Gltf raise @spec.GltfError {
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
  let total_u32 = @fixed.read_u32(bs, at=8, order=@fixed.Order::Little).unwrap_or(
    0U,
  )
  let total_i64 = total_u32.to_uint64().reinterpret_as_int64()
  if total_i64 > limits.max_buffer_bytes {
    raise Exceeded("GLB declared total length exceeds max_buffer_bytes")
  }
  let total_len = total_u32.reinterpret_as_int()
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
  while pos + 8 <= total_len {
    let chunk_len = @fixed.read_u32(bs, at=pos, order=@fixed.Order::Little)
      .unwrap_or(0U)
      .reinterpret_as_int()
    let chunk_type = @fixed.read_u32(bs, at=pos + 4, order=@fixed.Order::Little).unwrap_or(
      0U,
    )
    pos = pos + 8
    if chunk_len < 0 || chunk_len > total_len - pos {
      raise Truncated("GLB chunk exceeds container")
    }
    if chunk_type == chunk_bin && bin_chunk is None {
      ignore(limits.check_buffer_budget(0L, chunk_len.to_int64()))
      bin_chunk = Some(bs[pos:pos + chunk_len].to_owned())
    }
    pos = pos + chunk_len
  }
  load_json(json_text, bin_chunk?, resolver~, limits~, codecs~, strict~)
}
