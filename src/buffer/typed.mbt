///|
/// Read a `VEC2` accessor as typed `@moonmath.Vec2` elements.
pub fn read_accessor_vec2(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[@moonmath.Vec2] raise @spec.GltfError {
  let xs = read_accessor_f32(gltf, accessor_index)
  let out : Array[@moonmath.Vec2] = []
  let mut i = 0
  while i + 1 < xs.length() {
    out.push(@moonmath.Vec2::new(xs[i], xs[i + 1]))
    i = i + 2
  }
  out
}

///|
/// Read a `VEC3` accessor as typed `@moonmath.Vec3` elements.
pub fn read_accessor_vec3(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[@moonmath.Vec3] raise @spec.GltfError {
  let xs = read_accessor_f32(gltf, accessor_index)
  let out : Array[@moonmath.Vec3] = []
  let mut i = 0
  while i + 2 < xs.length() {
    out.push(@moonmath.Vec3::new(xs[i], xs[i + 1], xs[i + 2]))
    i = i + 3
  }
  out
}

///|
/// Read a `VEC4` accessor as typed `@moonmath.Vec4` elements.
pub fn read_accessor_vec4(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[@moonmath.Vec4] raise @spec.GltfError {
  let xs = read_accessor_f32(gltf, accessor_index)
  let out : Array[@moonmath.Vec4] = []
  let mut i = 0
  while i + 3 < xs.length() {
    out.push(@moonmath.Vec4::new(xs[i], xs[i + 1], xs[i + 2], xs[i + 3]))
    i = i + 4
  }
  out
}

///|
/// Read a `MAT4` accessor as typed column-major `@moonmath.Mat4` elements.
pub fn read_accessor_mat4(
  gltf : @spec.Gltf,
  accessor_index : Int32,
) -> Array[@moonmath.Mat4] raise @spec.GltfError {
  let xs = read_accessor_f32(gltf, accessor_index)
  let out : Array[@moonmath.Mat4] = []
  let mut i = 0
  while i + 15 < xs.length() {
    out.push(
      @moonmath.Mat4::from_cols(
        @moonmath.Vec4::new(xs[i], xs[i + 1], xs[i + 2], xs[i + 3]),
        @moonmath.Vec4::new(xs[i + 4], xs[i + 5], xs[i + 6], xs[i + 7]),
        @moonmath.Vec4::new(xs[i + 8], xs[i + 9], xs[i + 10], xs[i + 11]),
        @moonmath.Vec4::new(xs[i + 12], xs[i + 13], xs[i + 14], xs[i + 15]),
      ),
    )
    i = i + 16
  }
  out
}

///|
/// Stream a `VEC3` accessor directly from a 64-bit paged `&@slice.ByteSource`
/// without loading buffers larger than 2 GiB into memory.
pub fn read_source_vec3(
  src : &@slice.ByteSource,
  base_offset : Int64,
  count : Int32,
  byte_stride~ : Int32 = 12,
  limits~ : @spec.Limits = @spec.limits,
) -> Array[@moonmath.Vec3] raise @spec.GltfError {
  if base_offset < 0L || count < 0 || byte_stride < 12 {
    raise InvalidAccessor("invalid paged accessor arguments")
  }
  if count > limits.max_accessor_count {
    raise Exceeded("paged accessor count exceeds limit")
  }
  if count == 0 {
    return []
  }
  let end_off = base_offset +
    (count - 1).to_int64() * byte_stride.to_int64() +
    12L
  if end_off > src.length() {
    raise InvalidAccessor("paged accessor exceeds ByteSource length")
  }
  let out : Array[@moonmath.Vec3] = []
  for i = 0; i < count; i = i + 1 {
    let off = base_offset + i.to_int64() * byte_stride.to_int64()
    let raw = @slice.read_bytes_at(src, off, 12) catch {
      _ => raise IoError("failed reading paged ByteSource")
    }
    let x = @fixed.read_f32(raw[:], at=0, order=@fixed.Order::Little).unwrap_or(
      0.0,
    )
    let y = @fixed.read_f32(raw[:], at=4, order=@fixed.Order::Little).unwrap_or(
      0.0,
    )
    let z = @fixed.read_f32(raw[:], at=8, order=@fixed.Order::Little).unwrap_or(
      0.0,
    )
    out.push(@moonmath.Vec3::new(x, y, z))
  }
  out
}
