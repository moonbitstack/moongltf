///|
/// 4-byte GLB chunk padding never shrinks and is always 4-byte aligned.
pub fn law_glb_align4(
  n : Int32,
) -> Bool where {
  proof_require: n >= 0 && n <= 100000000,
  proof_ensure: res => res,
} {
  let rem = n % 4
  let a = if rem == 0 { n } else { n + (4 - rem) }
  a >= n && a % 4 == 0 && a - n < 4
}

///|
/// GLB total byte length bounds header + JSON chunk + optional BIN chunk.
pub fn law_glb_total_len(
  json_len : Int32,
  bin_len : Int32,
) -> Bool where {
  proof_require: json_len >= 0 &&
  bin_len >= 0 &&
  json_len <= 10000000 &&
  bin_len <= 10000000,
  proof_ensure: res => res,
} {
  let rj = json_len % 4
  let aj = if rj == 0 { json_len } else { json_len + (4 - rj) }
  let rb = bin_len % 4
  let ab = if rb == 0 { bin_len } else { bin_len + (4 - rb) }
  let total = 12 + 8 + aj + 8 + ab
  total >= 28 + json_len + bin_len && total % 4 == 0
}

///|
/// Accessor byte span is bounded below by its starting offset.
pub fn law_accessor_span(
  offset : Int32,
  count : Int32,
  stride : Int32,
) -> Bool where {
  proof_require: offset >= 0 &&
  count >= 0 &&
  stride >= 1 &&
  count <= 1000 &&
  stride <= 256 &&
  offset <= 1000000,
  proof_ensure: res => res,
} {
  let span = offset + count * stride
  span >= offset
}

///|
/// PBR scalar clamp stays within [0, 1000] millis.
pub fn law_pbr_clamp(
  x : Int32,
) -> Int32 where {
  proof_ensure: r => r >= 0 && r <= 1000,
} {
  if x < 0 {
    0
  } else if x > 1000 {
    1000
  } else {
    x
  }
}

///|
/// GLB v2 header is exactly 12 bytes (magic + version + total_length).
pub fn law_glb_header_len(
  hdr_len : Int32,
) -> Bool where {
  proof_require: hdr_len == 12,
  proof_ensure: res => res,
} {
  hdr_len == 12
}
