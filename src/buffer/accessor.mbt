///|
fn component_size(component_type : Int32) -> Int32? {
  match component_type {
    5120 | 5121 => Some(1)
    5122 | 5123 => Some(2)
    5125 | 5126 => Some(4)
    _ => None
  }
}

///|
fn num_components(accessor_type : String) -> Int32? {
  match accessor_type {
    "SCALAR" => Some(1)
    "VEC2" => Some(2)
    "VEC3" => Some(3)
    "VEC4" => Some(4)
    "MAT2" => Some(4)
    "MAT3" => Some(9)
    "MAT4" => Some(16)
    _ => None
  }
}

///|
/// Convert a raw integer component to normalized float per glTF 2.0 §3.11.
fn dequantize_component(
  raw : Float,
  component_type : Int32,
  normalized : Bool,
) -> Float {
  if !normalized {
    return raw
  }
  let d = raw.to_double()
  let out = match component_type {
    5120 => {
      let v = d / 127.0
      if v < -1.0 {
        -1.0
      } else {
        v
      }
    }
    5121 => d / 255.0
    5122 => {
      let v = d / 32767.0
      if v < -1.0 {
        -1.0
      } else {
        v
      }
    }
    5123 => d / 65535.0
    _ => d
  }
  Float::from_double(out)
}

///|
fn read_component_f32(
  buf : BytesView,
  off : Int32,
  component_type : Int32,
  normalized : Bool,
) -> Float raise @spec.GltfError {
  let raw : Float = match component_type {
    5126 =>
      match @fixed.read_f32(buf, at=off, order=@fixed.Order::Little) {
        Some(v) => v
        None => raise InvalidAccessor("failed to read f32")
      }
    5120 =>
      match @fixed.read_i8(buf, at=off) {
        Some(v) => Float::from_int(v)
        None => raise InvalidAccessor("failed to read i8")
      }
    5121 =>
      match @fixed.read_u8(buf, at=off) {
        Some(v) => Float::from_int(v)
        None => raise InvalidAccessor("failed to read u8")
      }
    5122 =>
      match @fixed.read_i16(buf, at=off, order=@fixed.Order::Little) {
        Some(v) => Float::from_int(v)
        None => raise InvalidAccessor("failed to read i16")
      }
    5123 =>
      match @fixed.read_u16(buf, at=off, order=@fixed.Order::Little) {
        Some(v) => Float::from_int(v)
        None => raise InvalidAccessor("failed to read u16")
      }
    5125 =>
      match @fixed.read_u32(buf, at=off, order=@fixed.Order::Little) {
        Some(v) => Float::from_double(v.to_double())
        None => raise InvalidAccessor("failed to read u32")
      }
    _ => raise InvalidAccessor("unsupported component type")
  }
  dequantize_component(raw, component_type, normalized)
}

///|
fn bv_bytes(
  gltf : @spec.Gltf,
  bv_idx : Int32,
) -> (Bytes, Int32, Int32, Int32?) raise @spec.GltfError {
  if bv_idx < 0 || bv_idx >= gltf.buffer_views.length() {
    raise InvalidAccessor("bufferView index out of range")
  }
  let bv = gltf.buffer_views[bv_idx]
  match bv.meshopt {
    Some(mv) => {
      let decoded = decode_meshopt_view(gltf, mv)
      (decoded, 0, decoded.length(), Some(mv.byte_stride))
    }
    None => {
      if bv.buffer < 0 || bv.buffer >= gltf.buffers.length() {
        raise InvalidAccessor("buffer index out of range")
      }
      let buf = gltf.buffers[bv.buffer]
      if bv.byte_offset < 0 ||
        bv.byte_length < 0 ||
        bv.byte_offset > buf.length() - bv.byte_length {
        raise InvalidAccessor("bufferView out of bounds")
      }
      (buf, bv.byte_offset, bv.byte_length, bv.byte_stride)
    }
  }
}

///|
/// Read an accessor as a flat array of `Float` components.
///
/// Supports interleaved `byteStride`, `EXT_meshopt_compression` views,
/// `KHR_mesh_quantization` normalization and `SparseAccessor` overlays.
pub fn read_accessor_f32(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[Float] raise @spec.GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  if acc.byte_offset < 0 || acc.count < 0 {
    raise InvalidAccessor("negative accessor offset or count")
  }
  let comps = match num_components(acc.accessor_type) {
    Some(c) => c
    None => raise InvalidAccessor("unknown accessor type")
  }
  let comp_sz = match component_size(acc.component_type) {
    Some(s) => s
    None => raise InvalidAccessor("unknown component type")
  }
  let elem_bytes = comps * comp_sz
  let out : Array[Float] = Array::make(acc.count * comps, 0.0)
  match acc.buffer_view {
    Some(bv_idx) => {
      let (buf, bv_off, bv_len, bv_stride) = bv_bytes(gltf, bv_idx)
      let stride = bv_stride.unwrap_or(elem_bytes)
      if stride < elem_bytes {
        raise InvalidAccessor("byteStride smaller than element size")
      }
      if acc.count > 0 {
        let span = acc.byte_offset.to_int64() +
          (acc.count - 1).to_int64() * stride.to_int64() +
          elem_bytes.to_int64()
        if span > bv_len.to_int64() {
          raise InvalidAccessor("accessor exceeds bufferView")
        }
      }
      let base = bv_off + acc.byte_offset
      for i = 0; i < acc.count; i = i + 1 {
        let elem_off = base + i * stride
        for c = 0; c < comps; c = c + 1 {
          out[i * comps + c] = read_component_f32(
            buf[:],
            elem_off + c * comp_sz,
            acc.component_type,
            acc.normalized,
          )
        }
      }
    }
    None =>
      if acc.sparse is None {
        raise InvalidAccessor("missing bufferView")
      }
  }
  match acc.sparse {
    Some(sp) => {
      if sp.count < 0 || sp.count > acc.count {
        raise InvalidAccessor("sparse count out of range")
      }
      let (ibuf, ioff, ilen, _) = bv_bytes(gltf, sp.indices.buffer_view)
      let (vbuf, voff, vlen, _) = bv_bytes(gltf, sp.values.buffer_view)
      let isz = match component_size(sp.indices.component_type) {
        Some(s) if sp.indices.component_type == 5121 ||
          sp.indices.component_type == 5123 ||
          sp.indices.component_type == 5125 => s
        _ => raise InvalidAccessor("invalid sparse indices component type")
      }
      if sp.indices.byte_offset < 0 ||
        sp.indices.byte_offset.to_int64() + sp.count.to_int64() * isz.to_int64() >
        ilen.to_int64() {
        raise InvalidAccessor("sparse indices out of bounds")
      }
      if sp.values.byte_offset < 0 ||
        sp.values.byte_offset.to_int64() +
        sp.count.to_int64() * elem_bytes.to_int64() >
        vlen.to_int64() {
        raise InvalidAccessor("sparse values out of bounds")
      }
      let mut prev_idx = -1
      for i = 0; i < sp.count; i = i + 1 {
        let ipos = ioff + sp.indices.byte_offset + i * isz
        let target_idx = match sp.indices.component_type {
          5121 => @fixed.read_u8(ibuf[:], at=ipos).unwrap_or(-1)
          5123 =>
            @fixed.read_u16(ibuf[:], at=ipos, order=@fixed.Order::Little).unwrap_or(
              -1,
            )
          _ =>
            @fixed.read_u32(ibuf[:], at=ipos, order=@fixed.Order::Little)
            .unwrap_or(0U)
            .reinterpret_as_int()
        }
        if target_idx <= prev_idx || target_idx < 0 || target_idx >= acc.count {
          raise InvalidAccessor("sparse index out of order or out of range")
        }
        prev_idx = target_idx
        let vpos = voff + sp.values.byte_offset + i * elem_bytes
        for c = 0; c < comps; c = c + 1 {
          out[target_idx * comps + c] = read_component_f32(
            vbuf[:],
            vpos + c * comp_sz,
            acc.component_type,
            acc.normalized,
          )
        }
      }
    }
    None => ()
  }
  out
}

///|
/// Read an accessor of 8-bit or 16-bit unsigned integers as `Int32` values.
pub fn read_accessor_u16(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[Int32] raise @spec.GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  if acc.component_type != 5121 && acc.component_type != 5123 {
    raise InvalidAccessor("accessor is not an unsigned 8/16-bit integer")
  }
  let bv_idx = match acc.buffer_view {
    Some(i) => i
    None => raise InvalidAccessor("missing bufferView")
  }
  let (buf, bv_off, bv_len, bv_stride) = bv_bytes(gltf, bv_idx)
  let comps = num_components(acc.accessor_type).unwrap_or(0)
  let comp_sz = component_size(acc.component_type).unwrap_or(0)
  let elem_bytes = comps * comp_sz
  let stride = bv_stride.unwrap_or(elem_bytes)
  if acc.byte_offset < 0 ||
    acc.count < 0 ||
    stride < elem_bytes ||
    (
      acc.count > 0 &&
      acc.byte_offset.to_int64() +
      (acc.count - 1).to_int64() * stride.to_int64() +
      elem_bytes.to_int64() >
      bv_len.to_int64()
    ) {
    raise InvalidAccessor("accessor exceeds bufferView")
  }
  let base = bv_off + acc.byte_offset
  let out : Array[Int32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = base + i * stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      let value = if acc.component_type == 5121 {
        @fixed.read_u8(buf[:], at=off).unwrap_or(0)
      } else {
        @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little).unwrap_or(0)
      }
      out.push(value)
    }
  }
  out
}

///|
/// Read an accessor of unsigned integers of 8, 16 or 32 bits as `UInt32`.
pub fn read_accessor_u32(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[UInt32] raise @spec.GltfError {
  if accessor_index < 0 || accessor_index >= gltf.accessors.length() {
    raise InvalidAccessor("accessor index out of range")
  }
  let acc = gltf.accessors[accessor_index]
  if acc.component_type != 5121 &&
    acc.component_type != 5123 &&
    acc.component_type != 5125 {
    raise InvalidAccessor("accessor is not an unsigned integer")
  }
  let bv_idx = match acc.buffer_view {
    Some(i) => i
    None => raise InvalidAccessor("missing bufferView")
  }
  let (buf, bv_off, bv_len, bv_stride) = bv_bytes(gltf, bv_idx)
  let comps = num_components(acc.accessor_type).unwrap_or(0)
  let comp_sz = component_size(acc.component_type).unwrap_or(0)
  let elem_bytes = comps * comp_sz
  let stride = bv_stride.unwrap_or(elem_bytes)
  if acc.byte_offset < 0 ||
    acc.count < 0 ||
    stride < elem_bytes ||
    (
      acc.count > 0 &&
      acc.byte_offset.to_int64() +
      (acc.count - 1).to_int64() * stride.to_int64() +
      elem_bytes.to_int64() >
      bv_len.to_int64()
    ) {
    raise InvalidAccessor("accessor exceeds bufferView")
  }
  let base = bv_off + acc.byte_offset
  let out : Array[UInt32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = base + i * stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      let value : UInt32 = match acc.component_type {
        5121 =>
          @fixed.read_u8(buf[:], at=off).unwrap_or(0).reinterpret_as_uint()
        5123 =>
          @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little)
          .unwrap_or(0)
          .reinterpret_as_uint()
        _ =>
          @fixed.read_u32(buf[:], at=off, order=@fixed.Order::Little).unwrap_or(
            0U,
          )
      }
      out.push(value)
    }
  }
  out
}
