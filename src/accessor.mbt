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
/// A validated accessor together with its slice of backing storage.
priv struct ResolvedAccessor {
  accessor : Accessor
  components : Int32
  component_size : Int32
  stride : Int32
  base : Int32
  buffer : Bytes
}

///|
fn resolve_accessor(
  gltf : Gltf,
  accessor_index : Int32,
) -> ResolvedAccessor raise GltfError {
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
  if bv.byte_offset < 0 ||
    bv.byte_length < 0 ||
    bv.byte_offset > buf.length() - bv.byte_length {
    raise InvalidAccessor("bufferView out of bounds")
  }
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
  let stride = bv.byte_stride.unwrap_or(elem_bytes)
  if stride < elem_bytes {
    raise InvalidAccessor("byteStride smaller than element size")
  }
  if acc.count > 0 {
    let span = acc.byte_offset.to_int64() +
      (acc.count - 1).to_int64() * stride.to_int64() +
      elem_bytes.to_int64()
    if span > bv.byte_length.to_int64() {
      raise InvalidAccessor("accessor exceeds bufferView")
    }
  }
  {
    accessor: acc,
    components: comps,
    component_size: comp_sz,
    stride,
    base: bv.byte_offset + acc.byte_offset,
    buffer: buf,
  }
}

///|
/// Read an accessor as a flat array of `Float` components.
///
/// Integer component types are widened to `Float`; `FLOAT` values are copied
/// verbatim. Values are stored row-major element by element, so a `VEC3`
/// accessor with three elements yields nine floats.
pub fn read_accessor_f32(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[Float] raise GltfError {
  let resolved = resolve_accessor(gltf, accessor_index)
  let acc = resolved.accessor
  let comps = resolved.components
  let comp_sz = resolved.component_size
  let buf = resolved.buffer
  let out : Array[Float] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = resolved.base + i * resolved.stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      let value : Float = match acc.component_type {
        5126 =>
          match @fixed.read_f32(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => v
            None => raise InvalidAccessor("failed to read f32")
          }
        5120 =>
          match @fixed.read_i8(buf[:], at=off) {
            Some(v) => Float::from_int(v)
            None => raise InvalidAccessor("failed to read i8")
          }
        5121 =>
          match @fixed.read_u8(buf[:], at=off) {
            Some(v) => Float::from_int(v)
            None => raise InvalidAccessor("failed to read u8")
          }
        5122 =>
          match @fixed.read_i16(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => Float::from_int(v)
            None => raise InvalidAccessor("failed to read i16")
          }
        5123 =>
          match @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => Float::from_int(v)
            None => raise InvalidAccessor("failed to read u16")
          }
        5125 =>
          match @fixed.read_u32(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => Float::from_double(v.to_double())
            None => raise InvalidAccessor("failed to read u32")
          }
        _ => raise InvalidAccessor("unsupported component type")
      }
      out.push(value)
    }
  }
  out
}

///|
/// Read an accessor of 8-bit or 16-bit unsigned integers as `Int32` values.
///
/// `UNSIGNED_BYTE` (`5121`) and `UNSIGNED_SHORT` (`5123`) component types are
/// accepted; other component types raise `InvalidAccessor`.
pub fn read_accessor_u16(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[Int32] raise GltfError {
  let resolved = resolve_accessor(gltf, accessor_index)
  let acc = resolved.accessor
  let comps = resolved.components
  let comp_sz = resolved.component_size
  let buf = resolved.buffer
  if acc.component_type != 5121 && acc.component_type != 5123 {
    raise InvalidAccessor("accessor is not an unsigned 8/16-bit integer")
  }
  let out : Array[Int32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = resolved.base + i * resolved.stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      let value = match acc.component_type {
        5121 =>
          match @fixed.read_u8(buf[:], at=off) {
            Some(v) => v
            None => raise InvalidAccessor("failed to read u8")
          }
        _ =>
          match @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => v
            None => raise InvalidAccessor("failed to read u16")
          }
      }
      out.push(value)
    }
  }
  out
}

///|
/// Read an accessor of unsigned integers of 8, 16 or 32 bits as `UInt32`.
///
/// `UNSIGNED_BYTE` (`5121`), `UNSIGNED_SHORT` (`5123`) and `UNSIGNED_INT`
/// (`5125`) component types are accepted; other component types raise
/// `InvalidAccessor`.
pub fn read_accessor_u32(
  gltf : Gltf,
  accessor_index : Int32,
) -> Array[UInt32] raise GltfError {
  let resolved = resolve_accessor(gltf, accessor_index)
  let acc = resolved.accessor
  let comps = resolved.components
  let comp_sz = resolved.component_size
  let buf = resolved.buffer
  if acc.component_type != 5121 &&
    acc.component_type != 5123 &&
    acc.component_type != 5125 {
    raise InvalidAccessor("accessor is not an unsigned integer")
  }
  let out : Array[UInt32] = []
  for i = 0; i < acc.count; i = i + 1 {
    let elem_off = resolved.base + i * resolved.stride
    for c = 0; c < comps; c = c + 1 {
      let off = elem_off + c * comp_sz
      let value : UInt32 = match acc.component_type {
        5121 =>
          match @fixed.read_u8(buf[:], at=off) {
            Some(v) => v.reinterpret_as_uint()
            None => raise InvalidAccessor("failed to read u8")
          }
        5123 =>
          match @fixed.read_u16(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => v.reinterpret_as_uint()
            None => raise InvalidAccessor("failed to read u16")
          }
        _ =>
          match @fixed.read_u32(buf[:], at=off, order=@fixed.Order::Little) {
            Some(v) => v
            None => raise InvalidAccessor("failed to read u32")
          }
      }
      out.push(value)
    }
  }
  out
}

///|
/// Compute the axis-aligned bounding box of every `POSITION` attribute in a mesh.
///
/// A mesh with no position data yields the zero box anchored at the origin.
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
