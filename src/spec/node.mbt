///|
/// Compute the node's local column-major 4x4 transform matrix.
pub fn Node::local_matrix(self : Node) -> @moonmath.Mat4 {
  match self.matrix {
    Some(m) if m.length() == 16 =>
      @moonmath.Mat4::from_cols(
        @moonmath.Vec4::new(
          Float::from_double(m[0]),
          Float::from_double(m[1]),
          Float::from_double(m[2]),
          Float::from_double(m[3]),
        ),
        @moonmath.Vec4::new(
          Float::from_double(m[4]),
          Float::from_double(m[5]),
          Float::from_double(m[6]),
          Float::from_double(m[7]),
        ),
        @moonmath.Vec4::new(
          Float::from_double(m[8]),
          Float::from_double(m[9]),
          Float::from_double(m[10]),
          Float::from_double(m[11]),
        ),
        @moonmath.Vec4::new(
          Float::from_double(m[12]),
          Float::from_double(m[13]),
          Float::from_double(m[14]),
          Float::from_double(m[15]),
        ),
      )
    _ => {
      let tx = if self.translation.length() > 0 {
        self.translation[0]
      } else {
        0.0
      }
      let ty = if self.translation.length() > 1 {
        self.translation[1]
      } else {
        0.0
      }
      let tz = if self.translation.length() > 2 {
        self.translation[2]
      } else {
        0.0
      }
      let qx = if self.rotation.length() > 0 { self.rotation[0] } else { 0.0 }
      let qy = if self.rotation.length() > 1 { self.rotation[1] } else { 0.0 }
      let qz = if self.rotation.length() > 2 { self.rotation[2] } else { 0.0 }
      let qw = if self.rotation.length() > 3 { self.rotation[3] } else { 1.0 }
      let sx = if self.scale.length() > 0 { self.scale[0] } else { 1.0 }
      let sy = if self.scale.length() > 1 { self.scale[1] } else { 1.0 }
      let sz = if self.scale.length() > 2 { self.scale[2] } else { 1.0 }
      let t = @moonmath.Vec3::new(
        Float::from_double(tx),
        Float::from_double(ty),
        Float::from_double(tz),
      )
      let r = @moonmath.Quat::new(
        Float::from_double(qx),
        Float::from_double(qy),
        Float::from_double(qz),
        Float::from_double(qw),
      )
      let s = @moonmath.Vec3::new(
        Float::from_double(sx),
        Float::from_double(sy),
        Float::from_double(sz),
      )
      @moonmath.Mat4::from_trs({ translation: t, rotation: r, scale: s, })
    }
  }
}

///|
/// Decompose a node's local matrix into `(translation, rotation_xyzw, scale)`.
pub fn Node::decompose_trs(
  self : Node,
) -> (Array[Double], Array[Double], Array[Double]) {
  match self.matrix {
    Some(m) if m.length() == 16 => {
      let t = [m[12], m[13], m[14]]
      let sx = (m[0] * m[0] + m[1] * m[1] + m[2] * m[2]).sqrt()
      let sy = (m[4] * m[4] + m[5] * m[5] + m[6] * m[6]).sqrt()
      let sz = (m[8] * m[8] + m[9] * m[9] + m[10] * m[10]).sqrt()
      let s = [sx, sy, sz]
      let r00 = if sx > 1.0e-12 { m[0] / sx } else { 1.0 }
      let r01 = if sy > 1.0e-12 { m[4] / sy } else { 0.0 }
      let r02 = if sz > 1.0e-12 { m[8] / sz } else { 0.0 }
      let r10 = if sx > 1.0e-12 { m[1] / sx } else { 0.0 }
      let r11 = if sy > 1.0e-12 { m[5] / sy } else { 1.0 }
      let r12 = if sz > 1.0e-12 { m[9] / sz } else { 0.0 }
      let r20 = if sx > 1.0e-12 { m[2] / sx } else { 0.0 }
      let r21 = if sy > 1.0e-12 { m[6] / sy } else { 0.0 }
      let r22 = if sz > 1.0e-12 { m[10] / sz } else { 1.0 }
      let trace = r00 + r11 + r22
      let (qx, qy, qz, qw) = if trace > 0.0 {
        let k = (trace + 1.0).sqrt() * 2.0
        ((r21 - r12) / k, (r02 - r20) / k, (r10 - r01) / k, 0.25 * k)
      } else if r00 > r11 && r00 > r22 {
        let k = (1.0 + r00 - r11 - r22).sqrt() * 2.0
        (0.25 * k, (r01 + r10) / k, (r02 + r20) / k, (r21 - r12) / k)
      } else if r11 > r22 {
        let k = (1.0 + r11 - r00 - r22).sqrt() * 2.0
        ((r01 + r10) / k, 0.25 * k, (r12 + r21) / k, (r02 - r20) / k)
      } else {
        let k = (1.0 + r22 - r00 - r11).sqrt() * 2.0
        ((r02 + r20) / k, (r12 + r21) / k, 0.25 * k, (r10 - r01) / k)
      }
      (t, [qx, qy, qz, qw], s)
    }
    _ => (self.translation, self.rotation, self.scale)
  }
}
