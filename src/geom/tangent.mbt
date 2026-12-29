///|
/// Generate orthogonalized tangent vectors with handedness (`w` in `{-1, +1}`)
/// following the MikkTSpace (Mikkelsen 2008) formulation.
pub fn compute_tangents(
  positions : ArrayView[@moonmath.Vec3],
  normals : ArrayView[@moonmath.Vec3],
  texcoords : ArrayView[@moonmath.Vec2],
  indices : ArrayView[UInt32],
) -> Array[@moonmath.Vec4] raise @spec.GltfError {
  let n = positions.length()
  if normals.length() != n || texcoords.length() != n {
    raise InvalidAsset("tangent attribute lengths must match")
  }
  let tan1 : Array[@moonmath.Vec3] = Array::make(
    n,
    @moonmath.Vec3::new(0.0, 0.0, 0.0),
  )
  let tan2 : Array[@moonmath.Vec3] = Array::make(
    n,
    @moonmath.Vec3::new(0.0, 0.0, 0.0),
  )
  let tri_count = if indices.length() > 0 {
    indices.length() / 3
  } else {
    n / 3
  }
  for t = 0; t < tri_count; t = t + 1 {
    let i0 = if indices.length() > 0 {
      indices[t * 3].reinterpret_as_int()
    } else {
      t * 3
    }
    let i1 = if indices.length() > 0 {
      indices[t * 3 + 1].reinterpret_as_int()
    } else {
      t * 3 + 1
    }
    let i2 = if indices.length() > 0 {
      indices[t * 3 + 2].reinterpret_as_int()
    } else {
      t * 3 + 2
    }
    if i0 < 0 || i0 >= n || i1 < 0 || i1 >= n || i2 < 0 || i2 >= n {
      raise InvalidAccessor("triangle index out of range in compute_tangents")
    }
    let p0 = positions[i0]
    let p1 = positions[i1]
    let p2 = positions[i2]
    let uv0 = texcoords[i0]
    let uv1 = texcoords[i1]
    let uv2 = texcoords[i2]
    let x1 = p1.x - p0.x
    let x2 = p2.x - p0.x
    let y1 = p1.y - p0.y
    let y2 = p2.y - p0.y
    let z1 = p1.z - p0.z
    let z2 = p2.z - p0.z
    let s1 = uv1.x - uv0.x
    let s2 = uv2.x - uv0.x
    let t1 = uv1.y - uv0.y
    let t2 = uv2.y - uv0.y
    let det = s1 * t2 - s2 * t1
    if det.to_double().abs() < 1.0e-12 {
      continue
    }
    let r = Float::from_double(1.0 / det.to_double())
    let sdir = @moonmath.Vec3::new(
      (t2 * x1 - t1 * x2) * r,
      (t2 * y1 - t1 * y2) * r,
      (t2 * z1 - t1 * z2) * r,
    )
    let tdir = @moonmath.Vec3::new(
      (s1 * x2 - s2 * x1) * r,
      (s1 * y2 - s2 * y1) * r,
      (s1 * z2 - s2 * z1) * r,
    )
    tan1[i0] = @moonmath.Vec3::new(
      tan1[i0].x + sdir.x,
      tan1[i0].y + sdir.y,
      tan1[i0].z + sdir.z,
    )
    tan1[i1] = @moonmath.Vec3::new(
      tan1[i1].x + sdir.x,
      tan1[i1].y + sdir.y,
      tan1[i1].z + sdir.z,
    )
    tan1[i2] = @moonmath.Vec3::new(
      tan1[i2].x + sdir.x,
      tan1[i2].y + sdir.y,
      tan1[i2].z + sdir.z,
    )
    tan2[i0] = @moonmath.Vec3::new(
      tan2[i0].x + tdir.x,
      tan2[i0].y + tdir.y,
      tan2[i0].z + tdir.z,
    )
    tan2[i1] = @moonmath.Vec3::new(
      tan2[i1].x + tdir.x,
      tan2[i1].y + tdir.y,
      tan2[i1].z + tdir.z,
    )
    tan2[i2] = @moonmath.Vec3::new(
      tan2[i2].x + tdir.x,
      tan2[i2].y + tdir.y,
      tan2[i2].z + tdir.z,
    )
  }
  let out : Array[@moonmath.Vec4] = []
  for i = 0; i < n; i = i + 1 {
    let nv = normals[i]
    let tv = tan1[i]
    let ndt = nv.dot(tv)
    let ortho = @moonmath.Vec3::new(
      tv.x - nv.x * ndt,
      tv.y - nv.y * ndt,
      tv.z - nv.z * ndt,
    )
    let dir = ortho.normalize_or(@moonmath.Vec3::new(1.0, 0.0, 0.0))
    let w : Float = if nv.cross(tv).dot(tan2[i]) < 0.0 { -1.0 } else { 1.0 }
    out.push(@moonmath.Vec4::new(dir.x, dir.y, dir.z, w))
  }
  out
}

///|
/// Recompute area-weighted smooth vertex normals for a triangle mesh.
pub fn compute_normals(
  positions : ArrayView[@moonmath.Vec3],
  indices : ArrayView[UInt32],
) -> Array[@moonmath.Vec3] raise @spec.GltfError {
  let n = positions.length()
  let acc : Array[@moonmath.Vec3] = Array::make(
    n,
    @moonmath.Vec3::new(0.0, 0.0, 0.0),
  )
  let tri_count = if indices.length() > 0 {
    indices.length() / 3
  } else {
    n / 3
  }
  for t = 0; t < tri_count; t = t + 1 {
    let i0 = if indices.length() > 0 {
      indices[t * 3].reinterpret_as_int()
    } else {
      t * 3
    }
    let i1 = if indices.length() > 0 {
      indices[t * 3 + 1].reinterpret_as_int()
    } else {
      t * 3 + 1
    }
    let i2 = if indices.length() > 0 {
      indices[t * 3 + 2].reinterpret_as_int()
    } else {
      t * 3 + 2
    }
    if i0 < 0 || i0 >= n || i1 < 0 || i1 >= n || i2 < 0 || i2 >= n {
      raise InvalidAccessor("triangle index out of range in compute_normals")
    }
    let e1 = @moonmath.Vec3::new(
      positions[i1].x - positions[i0].x,
      positions[i1].y - positions[i0].y,
      positions[i1].z - positions[i0].z,
    )
    let e2 = @moonmath.Vec3::new(
      positions[i2].x - positions[i0].x,
      positions[i2].y - positions[i0].y,
      positions[i2].z - positions[i0].z,
    )
    let fn_ = e1.cross(e2)
    acc[i0] = @moonmath.Vec3::new(
      acc[i0].x + fn_.x,
      acc[i0].y + fn_.y,
      acc[i0].z + fn_.z,
    )
    acc[i1] = @moonmath.Vec3::new(
      acc[i1].x + fn_.x,
      acc[i1].y + fn_.y,
      acc[i1].z + fn_.z,
    )
    acc[i2] = @moonmath.Vec3::new(
      acc[i2].x + fn_.x,
      acc[i2].y + fn_.y,
      acc[i2].z + fn_.z,
    )
  }
  acc.map(fn(v) { v.normalize_or(@moonmath.Vec3::new(0.0, 1.0, 0.0)) })
}
