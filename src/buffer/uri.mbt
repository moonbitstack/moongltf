///|
/// Decode a `data:` URI carrying a base64 payload into its media type and bytes.
///
/// Only `;base64` data URIs are accepted; other encodings raise
/// `InvalidDataUri`.
pub fn parse_data_uri(uri : String) -> (String, Bytes) raise @spec.GltfError {
  if !uri.has_prefix("data:") {
    raise InvalidDataUri("missing data: prefix")
  }
  let rest = uri[5:]
  let mut comma_idx : Int32? = None
  for i = 0; i < rest.length(); i = i + 1 {
    if rest[i] == ',' {
      comma_idx = Some(i)
      break
    }
  }
  let split = match comma_idx {
    Some(idx) => idx
    None => raise InvalidDataUri("missing comma separator")
  }
  let meta = rest[:split].to_owned()
  let payload = rest[split + 1:]
  if !meta.has_suffix(";base64") {
    raise InvalidDataUri("only ;base64 data URIs are supported")
  }
  let mime = meta[:meta.length() - 7].to_owned()
  let decoded = @base64.decode(payload) catch {
    _ => raise InvalidDataUri("invalid base64 payload")
  }
  (mime, decoded)
}

///|
/// Validate an external relative URI against path traversal using `@moonglob`.
pub fn check_safe_uri(uri : String) -> String raise @spec.GltfError {
  if uri.has_prefix("/") || uri.has_prefix("\\") || uri.contains("..") {
    raise PathDenied("unsafe external URI: " + uri)
  }
  if !@moonglob.is_safe_archive_entry(uri[:]) {
    raise PathDenied("external URI failed sandbox check: " + uri)
  }
  @moonglob.normalize_slashes(uri[:])
}

///|
/// Resolve a buffer or image URI using inline base64 or the injected resolver.
pub fn resolve_uri_bytes(
  uri : String,
  resolver : &@spec.BufferResolver,
) -> Bytes raise @spec.GltfError {
  if uri.has_prefix("data:") {
    return parse_data_uri(uri).1
  }
  let safe = check_safe_uri(uri)
  resolver.resolve_bytes(safe)
}

///|
/// Resolve an external URI as a paged 64-bit `&@slice.ByteSource` when supported.
pub fn resolve_uri_source(
  uri : String,
  resolver : &@spec.BufferResolver,
) -> &@slice.ByteSource raise @spec.GltfError {
  if uri.has_prefix("data:") {
    return @slice.BytesSource::of(parse_data_uri(uri).1[:])
  }
  let safe = check_safe_uri(uri)
  match resolver.resolve_source(safe) {
    Some(src) => src
    None => @slice.BytesSource::of(resolver.resolve_bytes(safe)[:])
  }
}

///|
fn image_bytes(
  gltf : @spec.Gltf,
  image_index : Int32,
  resolver : &@spec.BufferResolver,
) -> Bytes raise @spec.GltfError {
  if image_index < 0 || image_index >= gltf.images.length() {
    raise InvalidImage("image index out of range")
  }
  let img = gltf.images[image_index]
  match img.uri {
    Some(u) => resolve_uri_bytes(u, resolver)
    None =>
      match img.buffer_view {
        Some(bv_idx) => {
          if bv_idx < 0 || bv_idx >= gltf.buffer_views.length() {
            raise InvalidImage("bufferView index out of range")
          }
          let bv = gltf.buffer_views[bv_idx]
          if bv.buffer < 0 || bv.buffer >= gltf.buffers.length() {
            raise InvalidImage("buffer index out of range")
          }
          let buf = gltf.buffers[bv.buffer]
          if bv.byte_offset < 0 ||
            bv.byte_length < 0 ||
            bv.byte_offset > buf.length() - bv.byte_length {
            raise InvalidImage("image bufferView out of bounds")
          }
          buf[bv.byte_offset:bv.byte_offset + bv.byte_length].to_owned()
        }
        None => raise InvalidImage("image has neither uri nor bufferView")
      }
  }
}

///|
/// Decode the raster image stored in `images[image_index]`.
///
/// Supports inline `data:` URIs, bufferViews and optional external URIs via
/// `resolver`. Defaults to `DataUriResolver`.
pub fn decode_image(
  gltf : @spec.Gltf,
  image_index : Int32,
  resolver~ : &@spec.BufferResolver = @spec.DataUriResolver::new(),
) -> @raster.Image raise @spec.GltfError {
  let raw_bytes = image_bytes(gltf, image_index, resolver)
  @moonimage.decode(raw_bytes[:]) catch {
    _ => raise InvalidImage("raster image decode failed")
  }
}

///|
/// Read raw image bytes for `textures[texture_index]`, preferring
/// `KHR_texture_basisu` when `prefer_ktx2` is true and present.
pub fn resolve_texture_bytes(
  gltf : @spec.Gltf,
  texture_index : Int32,
  prefer_ktx2~ : Bool = false,
  resolver~ : &@spec.BufferResolver = @spec.DataUriResolver::new(),
) -> (Int32, Bytes) raise @spec.GltfError {
  if texture_index < 0 || texture_index >= gltf.textures.length() {
    raise InvalidImage("texture index out of range")
  }
  let tex = gltf.textures[texture_index]
  let img_idx = match (prefer_ktx2, tex.basisu, tex.source) {
    (true, Some(b), _) => b.source
    (_, _, Some(s)) => s
    (_, Some(b), None) => b.source
    _ => raise InvalidImage("texture has neither source nor basisu extension")
  }
  (img_idx, image_bytes(gltf, img_idx, resolver))
}
