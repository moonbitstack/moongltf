///|
/// What can go wrong while framing, parsing, validating or reading a glTF 2.0 asset.
#derive(Eq, Debug)
pub(all) suberror GltfError {
  /// The GLB header did not start with the ASCII magic `glTF`.
  InvalidMagic(UInt32)
  /// The GLB container version is not 2.
  UnsupportedVersion(UInt32)
  /// The input ended before the declared structure was complete.
  Truncated(String)
  /// The JSON payload of a glTF document or GLB chunk is not valid JSON.
  MalformedJson(String)
  /// A `data:` URI is not base64-encoded or carries an invalid payload.
  InvalidDataUri(String)
  /// An accessor index, bufferView or buffer is missing, out of range or short.
  InvalidAccessor(String)
  /// An image has no usable payload or is not a recognised raster format.
  InvalidImage(String)
  /// An extension listed in `extensionsRequired` is not supported.
  UnsupportedExtension(String)
  /// A configured resource quota or safety limit was exceeded.
  Exceeded(String)
  /// A cross-reference, hierarchy or schema constraint was violated.
  InvalidAsset(String)
  /// An external URI violated the sandbox path policy.
  PathDenied(String)
  /// A backing buffer resolver or paged source failed to supply bytes.
  IoError(String)
}

///|
pub fn GltfError::error_class(self : GltfError) -> @moonward.ErrorClass {
  match self {
    Exceeded(_) => @moonward.Exceeded
    IoError(_) => @moonward.Broken
    InvalidMagic(_)
    | UnsupportedVersion(_)
    | Truncated(_)
    | MalformedJson(_)
    | InvalidDataUri(_)
    | InvalidAccessor(_)
    | InvalidImage(_)
    | UnsupportedExtension(_)
    | InvalidAsset(_)
    | PathDenied(_) => @moonward.Refused
  }
}

///|
pub impl @moonward.ErrorClassified for GltfError with fn error_class(self) {
  GltfError::error_class(self)
}

///|
/// Resource quotas guarding glTF parsing, sparse expansion and meshopt decoding.
#derive(Eq, Debug)
pub(all) struct Limits {
  /// Maximum bytes accepted across all decoded buffers.
  max_buffer_bytes : Int64
  /// Maximum elements allowed in a single decoded accessor or sparse overlay.
  max_accessor_count : Int32
  /// Maximum number of entries accepted in any top-level JSON array.
  max_table_entries : Int32
  /// Maximum nesting depth permitted in the node hierarchy.
  max_node_depth : Int32
  /// Maximum bytes allowed when decoding a single meshopt-compressed view.
  max_meshopt_bytes : Int64
  /// Maximum raster image side length in pixels.
  max_image_dim : Int32
}

///|
/// Default safety limits suitable for interactive asset loaders.
pub let limits : Limits = {
  max_buffer_bytes: 536870912L,
  max_accessor_count: 16777216,
  max_table_entries: 131072,
  max_node_depth: 256,
  max_meshopt_bytes: 268435456L,
  max_image_dim: 16384,
}

///|
/// Resolve `Limits` by merging an optional base record with flat overrides.
#callsite(autofill(loc))
pub fn Limits::resolve(
  base? : Limits,
  max_buffer_bytes? : Int64,
  max_accessor_count? : Int32,
  max_table_entries? : Int32,
  max_node_depth? : Int32,
  max_meshopt_bytes? : Int64,
  max_image_dim? : Int32,
  wins~ : @moonknob.Wins = @moonknob.Wins::Extra,
  clash~ : @moonknob.OnClash[Limits] = @moonknob.OnClash::Ignore,
  loc~ : SourceLoc,
) -> Limits {
  let b = base.unwrap_or(limits)
  let m = @moonknob.Merge::new(wins)
  let merged : Limits = {
    max_buffer_bytes: m.pick(
      "max_buffer_bytes",
      b.max_buffer_bytes,
      max_buffer_bytes,
    ),
    max_accessor_count: m.pick(
      "max_accessor_count",
      b.max_accessor_count,
      max_accessor_count,
    ),
    max_table_entries: m.pick(
      "max_table_entries",
      b.max_table_entries,
      max_table_entries,
    ),
    max_node_depth: m.pick("max_node_depth", b.max_node_depth, max_node_depth),
    max_meshopt_bytes: m.pick(
      "max_meshopt_bytes",
      b.max_meshopt_bytes,
      max_meshopt_bytes,
    ),
    max_image_dim: m.pick("max_image_dim", b.max_image_dim, max_image_dim),
  }
  m.settle(clash, b, merged, "Limits", loc~)
}

///|
/// Check whether adding `delta` bytes to `used` stays within `limit`.
pub fn Limits::check_buffer_budget(
  self : Limits,
  used : Int64,
  delta : Int64,
) -> Int64 raise GltfError {
  if delta < 0L {
    raise InvalidAsset("negative buffer length")
  }
  if delta > self.max_buffer_bytes - used {
    raise Exceeded("buffer byte budget exceeded")
  }
  used + delta
}

///|
/// Open resolver supplying external buffer and image URI payloads.
///
/// Implementations may return in-memory bytes or a 64-bit random-access
/// `&@slice.ByteSource` to stream buffers larger than 2 GiB on demand.
pub(open) trait BufferResolver {
  /// Resolve an external URI into an owned byte buffer.
  fn resolve_bytes(Self, String) -> Bytes raise GltfError
  /// Optionally resolve an external URI as a paged 64-bit byte source.
  fn resolve_source(Self, String) -> &@slice.ByteSource? raise GltfError = _
}

///|
impl BufferResolver with fn resolve_source(self, uri) {
  let bytes = self.resolve_bytes(uri)
  Some(@slice.BytesSource::of(bytes[:]))
}

///|
/// Built-in resolver that rejects external URIs (only inline `data:` URIs work).
#derive(Eq, Debug)
pub(all) struct DataUriResolver {}

///|
pub fn DataUriResolver::new() -> DataUriResolver {
  DataUriResolver::{ }
}

///|
pub impl BufferResolver for DataUriResolver with fn resolve_bytes(_self, uri) {
  raise PathDenied("external URI rejected by DataUriResolver: " + uri)
}

///|
pub impl BufferResolver for DataUriResolver with fn resolve_source(_self, uri) {
  raise PathDenied("external URI rejected by DataUriResolver: " + uri)
}
