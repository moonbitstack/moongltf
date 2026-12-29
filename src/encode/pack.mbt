///|
fn zigzag32(v : Int32) -> UInt32 {
  ((v << 1) ^ (v >> 31)).reinterpret_as_uint()
}

///|
fn encode_varint(out : Buffer, value : UInt32) -> Unit {
  let mut v = value
  while v >= 0x80U {
    out.write_byte(((v & 0x7FU) | 0x80U).to_byte())
    v = v >> 7
  }
  out.write_byte(v.to_byte())
}

///|
/// Encode a raw vertex attribute buffer into `EXT_meshopt_compression` `ATTRIBUTES` format.
pub fn encode_meshopt_vertex(
  src : BytesView,
  count : Int32,
  stride : Int32,
) -> Bytes {
  let out = Buffer()
  out.write_byte(b'\xA1')
  let prev : FixedArray[Int32] = FixedArray::make(stride, 0)
  for i = 0; i < count; i = i + 1 {
    for s = 0; s < stride; s = s + 1 {
      let cur = src[i * stride + s].to_int()
      let diff = ((cur - prev[s] + 128) & 0xFF) - 128
      prev[s] = cur
      encode_varint(out, zigzag32(diff))
    }
  }
  out.to_bytes()
}

///|
/// Encode a 16-bit or 32-bit index buffer into `EXT_meshopt_compression` `INDICES` format.
pub fn encode_meshopt_index(
  src : BytesView,
  count : Int32,
  stride : Int32,
) -> Bytes {
  let out = Buffer()
  out.write_byte(b'\xD1')
  let mut last = 0
  for i = 0; i < count; i = i + 1 {
    let o = i * stride
    let cur = if stride == 2 {
      src[o].to_int() | (src[o + 1].to_int() << 8)
    } else {
      src[o].to_int() |
      (src[o + 1].to_int() << 8) |
      (src[o + 2].to_int() << 16) |
      (src[o + 3].to_int() << 24)
    }
    let diff = cur - last
    last = cur
    encode_varint(out, zigzag32(diff))
  }
  out.to_bytes()
}

///|
/// Quantize normalized floats in `[-1, 1]` to signed 16-bit `I16` (`KHR_mesh_quantization`).
pub fn quantize_i16_snorm(values : ArrayView[Float]) -> Bytes {
  let out = Buffer()
  for v in values {
    let clamped = v.to_double().clamp(min=-1.0, max=1.0)
    let q = (clamped * 32767.0).round().to_int().clamp(min=-32767, max=32767)
    @fixed.write_i16(out, q, order=@fixed.Order::Little)
  }
  out.to_bytes()
}

///|
/// Quantize normalized floats in `[0, 1]` to unsigned 16-bit `U16` (`KHR_mesh_quantization`).
pub fn quantize_u16_unorm(values : ArrayView[Float]) -> Bytes {
  let out = Buffer()
  for v in values {
    let clamped = v.to_double().clamp(min=0.0, max=1.0)
    let q = (clamped * 65535.0).round().to_int().clamp(min=0, max=65535)
    @fixed.write_u16(out, q, order=@fixed.Order::Little)
  }
  out.to_bytes()
}
