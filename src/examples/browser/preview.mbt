///|
let max_thumb_dim : Int32 = 128

///|
fn unsupported_preview_json(
  texture_index : Int32,
  image_index : Int32?,
  via_basisu : Bool,
  format_label : String,
  width : Int32,
  height : Int32,
  mip_count : Int32,
  note : String,
) -> Json {
  obj([
    ("ok", Json::boolean(false)),
    ("supported", Json::boolean(false)),
    ("texture_index", int_json(texture_index)),
    ("image_index", opt_int_json(image_index)),
    ("via_basisu", Json::boolean(via_basisu)),
    ("format_label", Json::string(format_label)),
    ("width", int_json(width)),
    ("height", int_json(height)),
    ("mip_count", int_json(mip_count)),
    ("note", Json::string(note)),
  ])
}

///|
fn preview_ktx2(
  texture_index : Int32,
  img_idx : Int32,
  via_basisu : Bool,
  bytes : BytesView,
) -> Json {
  if bytes.length() < 80 {
    return unsupported_preview_json(
      texture_index,
      Some(img_idx),
      via_basisu,
      "KTX2 · truncated",
      0,
      0,
      0,
      "Truncated KTX2 container (< 80-byte header).",
    )
  }
  let vk_format = read_u32_le(bytes, 12)
  let raw_w = read_u32_le(bytes, 20)
  let raw_h = read_u32_le(bytes, 24)
  let width = if raw_w < 1 { 1 } else { raw_w }
  let height = if raw_h < 1 { 1 } else { raw_h }
  let raw_levels = read_u32_le(bytes, 40)
  let mip_count = if raw_levels < 1 { 1 } else { raw_levels }
  let sc_code = read_u32_le(bytes, 44)
  let dfd_off = read_u32_le(bytes, 48)
  let dfd_len = read_u32_le(bytes, 52)
  let color_model = if dfd_off >= 0 &&
    dfd_len >= 0 &&
    dfd_offset_valid(dfd_off, dfd_len, bytes.length()) {
    match @ktx2.parse_dfd(bytes[dfd_off:dfd_off + dfd_len]) {
      Some(info) => info.color_model
      None => 0
    }
  } else {
    0
  }
  let label = ktx2_format_label(vk_format, sc_code, color_model)
  if sc_code != 0 {
    let sc_name = match sc_code {
      1 => "BasisLZ (ETC1S)"
      2 => "Zstandard"
      3 => "Zlib"
      _ => "supercompression #\{sc_code}"
    }
    return unsupported_preview_json(
      texture_index,
      Some(img_idx),
      via_basisu,
      label,
      width,
      height,
      mip_count,
      "Supercompressed KTX2 (\{sc_name}) header resolved; inline preview decodes uncompressed, ASTC and ETC2 mips.",
    )
  }
  let ktx = @ktx2.decode(bytes) catch {
    err =>
      return unsupported_preview_json(
        texture_index,
        Some(img_idx),
        via_basisu,
        label,
        width,
        height,
        mip_count,
        "KTX2 container could not be unpacked: \{err}.",
      )
  }
  let n_levels = ktx.levels.length()
  if n_levels <= 0 {
    return unsupported_preview_json(
      texture_index,
      Some(img_idx),
      via_basisu,
      label,
      width,
      height,
      0,
      "KTX2 container carries no mip levels.",
    )
  }
  let mut chosen = n_levels - 1
  for lvl in 0..<n_levels {
    let mw = if width >> lvl < 1 { 1 } else { width >> lvl }
    let mh = if height >> lvl < 1 { 1 } else { height >> lvl }
    if mw <= max_thumb_dim && mh <= max_thumb_dim {
      chosen = lvl
      break
    }
  }
  let mip_w = if width >> chosen < 1 { 1 } else { width >> chosen }
  let mip_h = if height >> chosen < 1 { 1 } else { height >> chosen }
  match
    decode_ktx2_mip_rgba(vk_format, ktx.levels[chosen].bytes[:], mip_w, mip_h) {
    Some(rgba) => {
      let (tw, th, thumb) = downsample_rgba8(
        rgba[:],
        mip_w,
        mip_h,
        max_thumb_dim,
      )
      obj([
        ("ok", Json::boolean(true)),
        ("supported", Json::boolean(true)),
        ("texture_index", int_json(texture_index)),
        ("image_index", int_json(img_idx)),
        ("via_basisu", Json::boolean(via_basisu)),
        ("format_label", Json::string(label)),
        ("width", int_json(width)),
        ("height", int_json(height)),
        ("mip_level", int_json(chosen)),
        ("mip_count", int_json(n_levels)),
        ("thumb_width", int_json(tw)),
        ("thumb_height", int_json(th)),
        ("rgba_base64", Json::string(@base64.encode(thumb))),
      ])
    }
    None =>
      unsupported_preview_json(
        texture_index,
        Some(img_idx),
        via_basisu,
        label,
        width,
        height,
        n_levels,
        "Header resolved for \{label}; inline pixel preview supports RGBA8/BGRA8/RGB8/RG8/R8, ASTC and ETC2.",
      )
  }
}

///|
fn dfd_offset_valid(off : Int32, len : Int32, total : Int32) -> Bool {
  off <= total && len <= total - off
}

///|
fn preview_raster(
  texture_index : Int32,
  img_idx : Int32,
  via_basisu : Bool,
  bytes : BytesView,
) -> Json {
  let fmt_name = @moonimage.sniff_header(bytes).format.to_string().to_upper() catch {
      _ => "RASTER"
    }
  let decoded = @moonimage.decode(bytes, format=@raster.PixelFormat::Rgba8) catch {
    _ =>
      return unsupported_preview_json(
        texture_index,
        Some(img_idx),
        via_basisu,
        fmt_name,
        0,
        0,
        1,
        "Embedded image payload could not be decoded as a supported raster format.",
      )
  }
  let rgba_img = decoded.convert(@raster.PixelFormat::Rgba8)
  let tight : Array[Byte] = []
  for y in 0..<rgba_img.height {
    let row = rgba_img.row(y) catch { _ => b""[:] }
    let row_bytes = rgba_img.width * 4
    for i in 0..<row_bytes {
      tight.push(if i < row.length() { row[i] } else { b'\xFF' })
    }
  }
  let raw_rgba = Bytes::from_array(tight)
  let (tw, th, thumb) = downsample_rgba8(
    raw_rgba[:],
    rgba_img.width,
    rgba_img.height,
    max_thumb_dim,
  )
  obj([
    ("ok", Json::boolean(true)),
    ("supported", Json::boolean(true)),
    ("texture_index", int_json(texture_index)),
    ("image_index", int_json(img_idx)),
    ("via_basisu", Json::boolean(via_basisu)),
    ("format_label", Json::string(fmt_name + " · RGBA8")),
    ("width", int_json(rgba_img.width)),
    ("height", int_json(rgba_img.height)),
    ("mip_level", int_json(0)),
    ("mip_count", int_json(1)),
    ("thumb_width", int_json(tw)),
    ("thumb_height", int_json(th)),
    ("rgba_base64", Json::string(@base64.encode(thumb))),
  ])
}

///|
fn decode_texture_preview(doc : @moongltf.Gltf?, texture_index : Int32) -> Json {
  let gltf = match doc {
    Some(g) => g
    None =>
      return unsupported_preview_json(
        texture_index,
        None,
        false,
        "none",
        0,
        0,
        0,
        "No parsed asset is currently cached in the inspector.",
      )
  }
  if texture_index < 0 || texture_index >= gltf.textures.length() {
    return unsupported_preview_json(
      texture_index,
      None,
      false,
      "unmapped",
      0,
      0,
      0,
      "Texture #\{texture_index} is not defined in the document's textures table.",
    )
  }
  let tex = gltf.textures[texture_index]
  let via_basisu = tex.basisu is Some(_)
  let expected_img = match (tex.basisu, tex.source) {
    (Some(b), _) => Some(b.source)
    (None, Some(s)) => Some(s)
    (None, None) => None
  }
  let (img_idx, bytes) = @moongltf.resolve_texture_bytes(
    gltf,
    texture_index,
    prefer_ktx2=true,
  ) catch {
    e => {
      let (_, msg) = gltf_error_pair(e)
      return unsupported_preview_json(
        texture_index,
        expected_img,
        via_basisu,
        "unresolved",
        0,
        0,
        0,
        "Could not resolve embedded bytes: \{msg}.",
      )
    }
  }
  if @ktx2.is_ktx2(bytes[:]) {
    preview_ktx2(texture_index, img_idx, via_basisu, bytes[:])
  } else {
    preview_raster(texture_index, img_idx, via_basisu, bytes[:])
  }
}

///|
test "basisu lamp, origami PNG and BasisLZ fallback preview cleanly" {
  let cat = builtin_catalog()
  assert_true(cat.contains("\"basisu\""))
  assert_true(cat.contains("\"Basisu Lamp\""))

  let doc = describe_glb(basisu_glb(), "Basisu Lamp (GLB)")
  guard doc is Object(root) else { fail("expected basisu doc") }
  guard root.get("textures") is Some(Array(texs)) && texs[0] is Object(t0) else {
    fail("expected textures[0]")
  }
  assert_eq(t0.get("source"), Some(Json::number(0.0)))
  assert_eq(t0.get("basisu_source"), Some(Json::number(1.0)))
  assert_eq(t0.get("resolved_image"), Some(Json::number(1.0)))

  guard decode_texture_preview(cached_doc.val, 0) is Object(p0) else {
    fail("expected basisu preview")
  }
  assert_eq(p0.get("ok"), Some(Json::boolean(true)))
  assert_eq(p0.get("image_index"), Some(Json::number(1.0)))
  assert_eq(p0.get("via_basisu"), Some(Json::boolean(true)))
  assert_eq(p0.get("mip_count"), Some(Json::number(3.0)))
  assert_eq(p0.get("thumb_width"), Some(Json::number(64.0)))
  guard p0.get("rgba_base64") is Some(String(b64)) else {
    fail("expected rgba_base64")
  }
  assert_eq(@base64.decode(b64[:]).length(), 64 * 64 * 4)
  assert_true(preview_texture(0).contains("\"image_index\":1"))

  let _ = load_builtin("origami")
  guard decode_texture_preview(cached_doc.val, 0) is Object(po) else {
    fail("expected origami preview")
  }
  assert_eq(po.get("ok"), Some(Json::boolean(true)))
  assert_eq(po.get("image_index"), Some(Json::number(0.0)))
  assert_eq(po.get("via_basisu"), Some(Json::boolean(false)))

  let hdr : FixedArray[Byte] = FixedArray::make(104, b'\x00')
  let magic = b"\xABKTX 20\xBB\r\n\x1A\n"
  for i in 0..<12 {
    hdr[i] = magic[i]
  }
  hdr[21] = b'\x01'
  hdr[24] = b'\x80'
  hdr[40] = b'\x04'
  hdr[44] = b'\x01'
  let ktx_uri = "data:image/ktx2;base64," +
    @base64.encode(Bytes::from_array(hdr))
  let _ = inspect_input(
    "{\"asset\":{\"version\":\"2.0\"},\"extensionsUsed\":[\"KHR_texture_basisu\"],\"textures\":[{\"extensions\":{\"KHR_texture_basisu\":{\"source\":0}}}],\"images\":[{\"mimeType\":\"image/ktx2\",\"uri\":\"" +
    ktx_uri +
    "\"}]}",
  )
  guard decode_texture_preview(cached_doc.val, 0) is Object(fo) else {
    fail("expected fallback preview")
  }
  assert_eq(fo.get("ok"), Some(Json::boolean(false)))
  assert_eq(fo.get("supported"), Some(Json::boolean(false)))
  assert_eq(fo.get("width"), Some(Json::number(256.0)))
  assert_eq(fo.get("height"), Some(Json::number(128.0)))
  assert_eq(fo.get("mip_count"), Some(Json::number(4.0)))
}
