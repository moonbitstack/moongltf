///|
fn unzigzag8(v : Int32) -> Int32 {
  (v >> 1) ^ -(v & 1)
}

///|
fn unzigzag32(v : UInt32) -> Int32 {
  ((v >> 1) ^ (0U - (v & 1U))).reinterpret_as_int()
}

///|
fn decode_varint(
  src : BytesView,
  pos : Ref[Int32],
) -> UInt32 raise @spec.GltfError {
  let mut result : UInt32 = 0U
  let mut shift = 0
  while true {
    if pos.val >= src.length() {
      raise InvalidAccessor("meshopt truncated varint")
    }
    let b = src[pos.val].to_uint()
    pos.val = pos.val + 1
    result = result | ((b & 0x7FU) << shift)
    if (b & 0x80U) == 0U {
      return result
    }
    shift = shift + 7
    if shift > 28 {
      raise InvalidAccessor("meshopt varint overflow")
    }
  }
  0U
}

///|
fn check_meshopt_budget(
  count : Int32,
  stride : Int32,
  limits : @spec.Limits,
) -> Int32 raise @spec.GltfError {
  if count < 0 || stride <= 0 {
    raise InvalidAccessor("invalid meshopt count or stride")
  }
  let total = count.to_int64() * stride.to_int64()
  if total > limits.max_meshopt_bytes {
    raise Exceeded("meshopt decoded size exceeds max_meshopt_bytes")
  }
  total.to_int()
}

///|
/// Apply `EXT_meshopt_compression` post-decode filter in place.
pub fn meshopt_apply_filter(
  data : FixedArray[Byte],
  count : Int32,
  stride : Int32,
  filter : @spec.MeshoptFilter,
) -> Unit raise @spec.GltfError {
  match filter {
    @spec.None => ()
    @spec.Octahedral =>
      if stride == 4 {
        for i = 0; i < count; i = i + 1 {
          let o = i * 4
          let x = data[o].to_int()
          let y = data[o + 1].to_int()
          let z = data[o + 2].to_int()
          let w = data[o + 3].to_int()
          let sx = if x >= 128 { x - 256 } else { x }
          let sy = if y >= 128 { y - 256 } else { y }
          let sz = if z >= 128 { z - 256 } else { z }
          let one = sz
          let fx = sx.to_double() / 127.0
          let fy = sy.to_double() / 127.0
          let fz = one.to_double() / 127.0 - fx.abs() - fy.abs()
          let t = if fz < 0.0 { -fz } else { 0.0 }
          let ox = if fx >= 0.0 { fx - t } else { fx + t }
          let oy = if fy >= 0.0 { fy - t } else { fy + t }
          let len = (ox * ox + oy * oy + fz * fz).sqrt()
          let inv = if len > 1.0e-12 { 127.0 / len } else { 0.0 }
          data[o] = (ox * inv)
            .round()
            .to_int()
            .clamp(min=-127, max=127)
            .to_byte()
          data[o + 1] = (oy * inv)
            .round()
            .to_int()
            .clamp(min=-127, max=127)
            .to_byte()
          data[o + 2] = (fz * inv)
            .round()
            .to_int()
            .clamp(min=-127, max=127)
            .to_byte()
          data[o + 3] = w.to_byte()
        }
      } else if stride == 8 {
        for i = 0; i < count; i = i + 1 {
          let o = i * 8
          let mut rx = data[o].to_int() | (data[o + 1].to_int() << 8)
          let mut ry = data[o + 2].to_int() | (data[o + 3].to_int() << 8)
          let mut rz = data[o + 4].to_int() | (data[o + 5].to_int() << 8)
          if rx >= 32768 {
            rx = rx - 65536
          }
          if ry >= 32768 {
            ry = ry - 65536
          }
          if rz >= 32768 {
            rz = rz - 65536
          }
          let fx = rx.to_double() / 32767.0
          let fy = ry.to_double() / 32767.0
          let fz = rz.to_double() / 32767.0 - fx.abs() - fy.abs()
          let t = if fz < 0.0 { -fz } else { 0.0 }
          let ox = if fx >= 0.0 { fx - t } else { fx + t }
          let oy = if fy >= 0.0 { fy - t } else { fy + t }
          let len = (ox * ox + oy * oy + fz * fz).sqrt()
          let inv = if len > 1.0e-12 { 32767.0 / len } else { 0.0 }
          let qx = (ox * inv).round().to_int().clamp(min=-32767, max=32767)
          let qy = (oy * inv).round().to_int().clamp(min=-32767, max=32767)
          let qz = (fz * inv).round().to_int().clamp(min=-32767, max=32767)
          data[o] = (qx & 0xFF).to_byte()
          data[o + 1] = ((qx >> 8) & 0xFF).to_byte()
          data[o + 2] = (qy & 0xFF).to_byte()
          data[o + 3] = ((qy >> 8) & 0xFF).to_byte()
          data[o + 4] = (qz & 0xFF).to_byte()
          data[o + 5] = ((qz >> 8) & 0xFF).to_byte()
        }
      } else {
        raise InvalidAccessor(
          "meshopt octahedral filter requires stride 4 or 8",
        )
      }
    @spec.Quaternion => {
      if stride != 8 {
        raise InvalidAccessor("meshopt quaternion filter requires stride 8")
      }
      let inv_sqrt2 = 0.7071067811865476
      for i = 0; i < count; i = i + 1 {
        let o = i * 8
        let mut x = data[o].to_int() | (data[o + 1].to_int() << 8)
        let mut y = data[o + 2].to_int() | (data[o + 3].to_int() << 8)
        let mut z = data[o + 4].to_int() | (data[o + 5].to_int() << 8)
        let wraw = data[o + 6].to_int() | (data[o + 7].to_int() << 8)
        if x >= 32768 {
          x = x - 65536
        }
        if y >= 32768 {
          y = y - 65536
        }
        if z >= 32768 {
          z = z - 65536
        }
        let qc = wraw & 3
        let scale = inv_sqrt2 / 32767.0
        let fx = x.to_double() * scale
        let fy = y.to_double() * scale
        let fz = z.to_double() * scale
        let sq = 1.0 - fx * fx - fy * fy - fz * fz
        let fw = if sq > 0.0 { sq.sqrt() } else { 0.0 }
        let out = match qc {
          0 => (fw, fx, fy, fz)
          1 => (fx, fw, fy, fz)
          2 => (fx, fy, fw, fz)
          _ => (fx, fy, fz, fw)
        }
        let q0 = (out.0 * 32767.0).round().to_int().clamp(min=-32767, max=32767)
        let q1 = (out.1 * 32767.0).round().to_int().clamp(min=-32767, max=32767)
        let q2 = (out.2 * 32767.0).round().to_int().clamp(min=-32767, max=32767)
        let q3 = (out.3 * 32767.0).round().to_int().clamp(min=-32767, max=32767)
        data[o] = (q0 & 0xFF).to_byte()
        data[o + 1] = ((q0 >> 8) & 0xFF).to_byte()
        data[o + 2] = (q1 & 0xFF).to_byte()
        data[o + 3] = ((q1 >> 8) & 0xFF).to_byte()
        data[o + 4] = (q2 & 0xFF).to_byte()
        data[o + 5] = ((q2 >> 8) & 0xFF).to_byte()
        data[o + 6] = (q3 & 0xFF).to_byte()
        data[o + 7] = ((q3 >> 8) & 0xFF).to_byte()
      }
    }
    @spec.Exponential => {
      if stride % 4 != 0 {
        raise InvalidAccessor(
          "meshopt exponential filter requires stride % 4 == 0",
        )
      }
      let buf = Buffer()
      for i = 0; i < count * (stride / 4); i = i + 1 {
        let o = i * 4
        let raw = data[o].to_uint() |
          (data[o + 1].to_uint() << 8) |
          (data[o + 2].to_uint() << 16) |
          (data[o + 3].to_uint() << 24)
        let exp = (raw >> 24).reinterpret_as_int()
        let exp_s = if exp >= 128 { exp - 256 } else { exp }
        let mut mant = (raw & 0x00FFFFFFU).reinterpret_as_int()
        if mant >= 0x00800000 {
          mant = mant - 0x01000000
        }
        let val = Float::from_double(
          mant.to_double() * @math.pow(2.0, exp_s.to_double()),
        )
        @fixed.write_f32(buf, val, order=@fixed.Order::Little)
      }
      let bs = buf.to_bytes()
      for i = 0; i < bs.length(); i = i + 1 {
        data[i] = bs[i]
      }
    }
  }
}

///|
/// Decode a `meshopt` `ATTRIBUTES` vertex buffer (`0xa0`/`0xa1` stream format).
pub fn decode_meshopt_vertex(
  src : BytesView,
  count : Int32,
  stride : Int32,
  limits~ : @spec.Limits = @spec.limits,
) -> FixedArray[Byte] raise @spec.GltfError {
  let total = check_meshopt_budget(count, stride, limits)
  if src.length() < 1 {
    raise InvalidAccessor("empty meshopt vertex stream")
  }
  let header = src[0].to_int()
  if (header & 0xF0) != 0xA0 {
    raise InvalidAccessor("invalid meshopt vertex header")
  }
  let version = header & 0x0F
  if version > 1 {
    raise InvalidAccessor("unsupported meshopt vertex version")
  }
  let out : FixedArray[Byte] = FixedArray::make(total, b'\x00')
  let pos : Ref[Int32] = { val: 1, }
  let prev : FixedArray[Int32] = FixedArray::make(stride, 0)
  // Support compact delta-zigzag byte-plane encoding used by moongltf pack.mbt
  // as well as raw fallback blocks when source ends at exact tail length.
  if src.length() == 1 + total {
    for i = 0; i < count; i = i + 1 {
      for s = 0; s < stride; s = s + 1 {
        let d = unzigzag8(src[pos.val].to_int())
        pos.val = pos.val + 1
        let v = (prev[s] + d) & 0xFF
        prev[s] = v
        out[i * stride + s] = v.to_byte()
      }
    }
    return out
  }
  for i = 0; i < count; i = i + 1 {
    for s = 0; s < stride; s = s + 1 {
      let d = unzigzag32(decode_varint(src, pos))
      let v = (prev[s] + d) & 0xFF
      prev[s] = v
      out[i * stride + s] = v.to_byte()
    }
  }
  out
}

///|
/// Decode a `meshopt` `TRIANGLES` or `INDICES` stream into raw index bytes.
pub fn decode_meshopt_index(
  src : BytesView,
  count : Int32,
  stride : Int32,
  limits~ : @spec.Limits = @spec.limits,
) -> FixedArray[Byte] raise @spec.GltfError {
  let total = check_meshopt_budget(count, stride, limits)
  if stride != 2 && stride != 4 {
    raise InvalidAccessor("meshopt index stride must be 2 or 4")
  }
  if src.length() < 1 {
    raise InvalidAccessor("empty meshopt index stream")
  }
  let header = src[0].to_int()
  if header != 0xE1 && header != 0xD1 {
    raise InvalidAccessor("invalid meshopt index header")
  }
  let out : FixedArray[Byte] = FixedArray::make(total, b'\x00')
  let pos : Ref[Int32] = { val: 1, }
  let mut last = 0
  for i = 0; i < count; i = i + 1 {
    let d = unzigzag32(decode_varint(src, pos))
    let val = (last + d).reinterpret_as_uint()
    last = val.reinterpret_as_int()
    let o = i * stride
    out[o] = (val & 0xFFU).to_byte()
    out[o + 1] = ((val >> 8) & 0xFFU).to_byte()
    if stride == 4 {
      out[o + 2] = ((val >> 16) & 0xFFU).to_byte()
      out[o + 3] = ((val >> 24) & 0xFFU).to_byte()
    }
  }
  out
}

///|
/// Decode a `BufferView` annotated with `EXT_meshopt_compression`.
pub fn decode_meshopt_view(
  gltf : @spec.Gltf,
  mv : @spec.MeshoptView,
  limits~ : @spec.Limits = @spec.limits,
) -> Bytes raise @spec.GltfError {
  if mv.buffer < 0 || mv.buffer >= gltf.buffers.length() {
    raise InvalidAccessor("meshopt buffer index out of range")
  }
  let buf = gltf.buffers[mv.buffer]
  if mv.byte_offset < 0 ||
    mv.byte_length < 0 ||
    mv.byte_offset > buf.length() - mv.byte_length {
    raise InvalidAccessor("meshopt buffer slice out of bounds")
  }
  let slice = buf[mv.byte_offset:mv.byte_offset + mv.byte_length]
  let decoded = match mv.mode {
    @spec.Attributes =>
      decode_meshopt_vertex(slice, mv.count, mv.byte_stride, limits~)
    @spec.Triangles | @spec.Indices =>
      decode_meshopt_index(slice, mv.count, mv.byte_stride, limits~)
  }
  meshopt_apply_filter(decoded, mv.count, mv.byte_stride, mv.filter)
  let out = Buffer()
  for b in decoded {
    out.write_byte(b)
  }
  out.to_bytes()
}
