///|
fn read_u32_le(b : BytesView, off : Int32) -> Int32 {
  b[off].to_int() |
  (b[off + 1].to_int() << 8) |
  (b[off + 2].to_int() << 16) |
  (b[off + 3].to_int() << 24)
}

///|
fn astc_block_dims(vk_format : Int32) -> (Int32, Int32, Bool)? {
  if vk_format < 157 || vk_format > 184 {
    return None
  }
  let pair = (vk_format - 157) / 2
  let srgb = (vk_format - 157) % 2 == 1
  let (bw, bh) = match pair {
    0 => (4, 4)
    1 => (5, 4)
    2 => (5, 5)
    3 => (6, 5)
    4 => (6, 6)
    5 => (8, 5)
    6 => (8, 6)
    7 => (8, 8)
    8 => (10, 5)
    9 => (10, 6)
    10 => (10, 8)
    11 => (10, 10)
    12 => (12, 10)
    _ => (12, 12)
  }
  Some((bw, bh, srgb))
}

///|
fn ktx2_format_label(
  vk_format : Int32,
  sc_code : Int32,
  color_model : Int32,
) -> String {
  let base = match vk_format {
    37 => "RGBA8 UNORM"
    43 => "RGBA8 sRGB"
    44 => "BGRA8 UNORM"
    50 => "BGRA8 sRGB"
    23 => "RGB8 UNORM"
    29 => "RGB8 sRGB"
    16 => "RG8 UNORM"
    22 => "RG8 sRGB"
    9 => "R8 UNORM"
    15 => "R8 sRGB"
    147 => "ETC2 RGB8"
    148 => "ETC2 sRGB"
    0 =>
      match color_model {
        163 => "BasisU ETC1S"
        166 => "BasisU UASTC"
        _ => "VK_FORMAT_UNDEFINED"
      }
    _ =>
      match astc_block_dims(vk_format) {
        Some((bw, bh, srgb)) =>
          "ASTC \{bw}x\{bh} " + (if srgb { "sRGB" } else { "UNORM" })
        None => "VkFormat(\{vk_format})"
      }
  }
  let sc = match sc_code {
    0 => ""
    1 => " + BasisLZ"
    2 => " + Zstd"
    3 => " + Zlib"
    _ => " + SC(\{sc_code})"
  }
  "KTX2 · " + base + sc
}

///|
fn clamp_span_end(start : Int32, raw_end : Int32, limit : Int32) -> Int32 {
  if raw_end <= start {
    if start + 1 <= limit {
      start + 1
    } else {
      limit
    }
  } else if raw_end > limit {
    limit
  } else {
    raw_end
  }
}

///|
fn downsample_rgba8(
  rgba : BytesView,
  w : Int32,
  h : Int32,
  max_dim : Int32,
) -> (Int32, Int32, Bytes) {
  let sw = if w < 1 { 1 } else { w }
  let sh = if h < 1 { 1 } else { h }
  let needed = sw * sh * 4
  if sw <= max_dim && sh <= max_dim && rgba.length() >= needed {
    return (sw, sh, rgba[:needed].to_owned())
  }
  let (tw, th) = if sw <= max_dim && sh <= max_dim {
    (sw, sh)
  } else if sw >= sh {
    let nh = (sh * max_dim + sw / 2) / sw
    (max_dim, if nh < 1 { 1 } else { nh })
  } else {
    let nw = (sw * max_dim + sh / 2) / sh
    (if nw < 1 { 1 } else { nw }, max_dim)
  }
  let out : FixedArray[Byte] = FixedArray::make(tw * th * 4, b'\xFF')
  for ty in 0..<th {
    let y0 = ty * sh / th
    let y1 = clamp_span_end(y0, (ty + 1) * sh / th, sh)
    for tx in 0..<tw {
      let x0 = tx * sw / tw
      let x1 = clamp_span_end(x0, (tx + 1) * sw / tw, sw)
      let mut sr = 0
      let mut sg = 0
      let mut sb = 0
      let mut sa = 0
      let mut cnt = 0
      for sy in y0..<y1 {
        for sx in x0..<x1 {
          let src = (sy * sw + sx) * 4
          if src + 3 < rgba.length() {
            sr = sr + rgba[src].to_int()
            sg = sg + rgba[src + 1].to_int()
            sb = sb + rgba[src + 2].to_int()
            sa = sa + rgba[src + 3].to_int()
            cnt = cnt + 1
          }
        }
      }
      let dst = (ty * tw + tx) * 4
      if cnt > 0 {
        out[dst] = ((sr + cnt / 2) / cnt).to_byte()
        out[dst + 1] = ((sg + cnt / 2) / cnt).to_byte()
        out[dst + 2] = ((sb + cnt / 2) / cnt).to_byte()
        out[dst + 3] = ((sa + cnt / 2) / cnt).to_byte()
      }
    }
  }
  (tw, th, Bytes::from_array(out))
}

///|
fn decode_etc2_mip(payload : BytesView, mw : Int32, mh : Int32) -> Bytes? {
  let bx_count = (mw + 3) / 4
  let by_count = (mh + 3) / 4
  if payload.length() < bx_count * by_count * 8 {
    return None
  }
  let out : FixedArray[Byte] = FixedArray::make(mw * mh * 4, b'\xFF')
  for by in 0..<by_count {
    for bx in 0..<bx_count {
      let off = (by * bx_count + bx) * 8
      let blk = @ktx2.decode_etc2_block(payload[off:off + 8])
      for ly in 0..<4 {
        let gy = by * 4 + ly
        if gy >= mh {
          continue
        }
        for lx in 0..<4 {
          let gx = bx * 4 + lx
          if gx >= mw {
            continue
          }
          let s = (ly * 4 + lx) * 4
          let d = (gy * mw + gx) * 4
          out[d] = blk[s]
          out[d + 1] = blk[s + 1]
          out[d + 2] = blk[s + 2]
          out[d + 3] = blk[s + 3]
        }
      }
    }
  }
  Some(Bytes::from_array(out))
}

///|
fn decode_ktx2_mip_rgba(
  vk_format : Int32,
  payload : BytesView,
  mw : Int32,
  mh : Int32,
) -> Bytes? {
  let pixels = mw * mh
  if pixels <= 0 {
    return None
  }
  match vk_format {
    37 | 43 =>
      if payload.length() >= pixels * 4 {
        Some(payload[:pixels * 4].to_owned())
      } else {
        None
      }
    44 | 50 => {
      if payload.length() < pixels * 4 {
        return None
      }
      let out : FixedArray[Byte] = FixedArray::make(pixels * 4, b'\xFF')
      for i in 0..<pixels {
        let o = i * 4
        out[o] = payload[o + 2]
        out[o + 1] = payload[o + 1]
        out[o + 2] = payload[o]
        out[o + 3] = payload[o + 3]
      }
      Some(Bytes::from_array(out))
    }
    23 | 29 => {
      if payload.length() < pixels * 3 {
        return None
      }
      let out : FixedArray[Byte] = FixedArray::make(pixels * 4, b'\xFF')
      for i in 0..<pixels {
        let s = i * 3
        let d = i * 4
        out[d] = payload[s]
        out[d + 1] = payload[s + 1]
        out[d + 2] = payload[s + 2]
        out[d + 3] = b'\xFF'
      }
      Some(Bytes::from_array(out))
    }
    16 | 22 => {
      if payload.length() < pixels * 2 {
        return None
      }
      let out : FixedArray[Byte] = FixedArray::make(pixels * 4, b'\xFF')
      for i in 0..<pixels {
        let s = i * 2
        let d = i * 4
        out[d] = payload[s]
        out[d + 1] = payload[s + 1]
        out[d + 2] = b'\x00'
        out[d + 3] = b'\xFF'
      }
      Some(Bytes::from_array(out))
    }
    9 | 15 => {
      if payload.length() < pixels {
        return None
      }
      let out : FixedArray[Byte] = FixedArray::make(pixels * 4, b'\xFF')
      for i in 0..<pixels {
        let v = payload[i]
        let d = i * 4
        out[d] = v
        out[d + 1] = v
        out[d + 2] = v
        out[d + 3] = b'\xFF'
      }
      Some(Bytes::from_array(out))
    }
    147 | 148 => decode_etc2_mip(payload, mw, mh)
    _ =>
      match astc_block_dims(vk_format) {
        Some((bw, bh, _)) => {
          let bx_count = (mw + bw - 1) / bw
          let by_count = (mh + bh - 1) / bh
          if payload.length() < bx_count * by_count * 16 {
            return None
          }
          Some(
            Bytes::from_array(@ktx2.decode_astc_image(payload, mw, mh, bw, bh)),
          )
        }
        None => None
      }
  }
}
