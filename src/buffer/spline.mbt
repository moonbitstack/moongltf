///|
/// Sample an animation channel at time `time` seconds using `STEP`, `LINEAR`
/// (with shortest-arc quaternion slerp for `rotation`), or `CUBICSPLINE`
/// Hermite interpolation (`in_tangent`, `value`, `out_tangent` triplets).
pub fn sample_sampler(
  gltf : @spec.Gltf,
  sampler : @spec.AnimationSampler,
  time : Double,
  is_rotation~ : Bool = false,
) -> Array[Double] raise @spec.GltfError {
  let times = read_accessor_f32(gltf, sampler.input)
  let values = read_accessor_f32(gltf, sampler.output)
  let n = times.length()
  if n == 0 {
    raise InvalidAccessor("animation sampler has zero keyframes")
  }
  let is_cubic = sampler.interpolation == "CUBICSPLINE"
  let denom = if is_cubic { n * 3 } else { n }
  if denom == 0 || values.length() % denom != 0 {
    raise InvalidAccessor("animation output length does not match input")
  }
  let stride = values.length() / denom
  let frame_val = fn(kf : Int32, slot : Int32, c : Int32) -> Double {
    let idx = if is_cubic {
      (kf * 3 + slot) * stride + c
    } else {
      kf * stride + c
    }
    values[idx].to_double()
  }
  if time <= times[0].to_double() || n == 1 {
    let out : Array[Double] = []
    for c = 0; c < stride; c = c + 1 {
      out.push(frame_val(0, 1, c))
    }
    return out
  }
  if time >= times[n - 1].to_double() {
    let out : Array[Double] = []
    for c = 0; c < stride; c = c + 1 {
      out.push(frame_val(n - 1, 1, c))
    }
    return out
  }
  let mut lo = 0
  let mut hi = n - 1
  while lo + 1 < hi {
    let mid = (lo + hi) / 2
    if times[mid].to_double() <= time {
      lo = mid
    } else {
      hi = mid
    }
  }
  if sampler.interpolation == "STEP" {
    let out : Array[Double] = []
    for c = 0; c < stride; c = c + 1 {
      out.push(frame_val(lo, 1, c))
    }
    return out
  }
  let t0 = times[lo].to_double()
  let t1 = times[hi].to_double()
  let dt = t1 - t0
  let u = if dt > 1.0e-12 { (time - t0) / dt } else { 0.0 }
  if is_cubic {
    let u2 = u * u
    let u3 = u2 * u
    let h00 = 2.0 * u3 - 3.0 * u2 + 1.0
    let h10 = u3 - 2.0 * u2 + u
    let h01 = -2.0 * u3 + 3.0 * u2
    let h11 = u3 - u2
    let out : Array[Double] = []
    for c = 0; c < stride; c = c + 1 {
      let v0 = frame_val(lo, 1, c)
      let m0 = frame_val(lo, 2, c) * dt
      let v1 = frame_val(hi, 1, c)
      let m1 = frame_val(hi, 0, c) * dt
      out.push(h00 * v0 + h10 * m0 + h01 * v1 + h11 * m1)
    }
    if is_rotation && stride == 4 {
      let len = (out[0] * out[0] +
      out[1] * out[1] +
      out[2] * out[2] +
      out[3] * out[3]).sqrt()
      if len > 1.0e-12 {
        return [out[0] / len, out[1] / len, out[2] / len, out[3] / len]
      }
    }
    return out
  }
  if is_rotation && stride == 4 {
    let q0 = @moonmath.Quat::new(
      Float::from_double(frame_val(lo, 1, 0)),
      Float::from_double(frame_val(lo, 1, 1)),
      Float::from_double(frame_val(lo, 1, 2)),
      Float::from_double(frame_val(lo, 1, 3)),
    ).normalize()
    let q1 = @moonmath.Quat::new(
      Float::from_double(frame_val(hi, 1, 0)),
      Float::from_double(frame_val(hi, 1, 1)),
      Float::from_double(frame_val(hi, 1, 2)),
      Float::from_double(frame_val(hi, 1, 3)),
    ).normalize()
    let qr = q0.slerp(q1, Float::from_double(u))
    return [
      qr.x.to_double(),
      qr.y.to_double(),
      qr.z.to_double(),
      qr.w.to_double(),
    ]
  }
  let out : Array[Double] = []
  for c = 0; c < stride; c = c + 1 {
    let v0 = frame_val(lo, 1, c)
    let v1 = frame_val(hi, 1, c)
    out.push(v0 + (v1 - v0) * u)
  }
  out
}

///|
/// Sample a specific channel of an `AnimationClip` at `time` seconds.
pub fn sample_channel(
  gltf : @spec.Gltf,
  clip : @spec.AnimationClip,
  channel_index : Int32,
  time : Double,
) -> Array[Double] raise @spec.GltfError {
  if channel_index < 0 || channel_index >= clip.channels.length() {
    raise InvalidAccessor("animation channel index out of range")
  }
  let ch = clip.channels[channel_index]
  if ch.sampler < 0 || ch.sampler >= clip.samplers.length() {
    raise InvalidAccessor("animation sampler index out of range")
  }
  sample_sampler(
    gltf,
    clip.samplers[ch.sampler],
    time,
    is_rotation=ch.target_path == "rotation",
  )
}
