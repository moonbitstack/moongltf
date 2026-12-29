///|
/// Light type defined by `KHR_lights_punctual`.
#derive(Eq, Debug)
pub(all) enum LightKind {
  Directional
  Point
  Spot(inner_cone_angle~ : Double, outer_cone_angle~ : Double)
}

///|
/// One punctual light from `KHR_lights_punctual`.
#derive(Eq, Debug)
pub(all) struct PunctualLight {
  name : String?
  color : Array[Double]
  intensity : Double
  kind : LightKind
  range : Double?
}

///|
/// Per-node `EXT_mesh_gpu_instancing` accessor bindings.
#derive(Eq, Debug)
pub(all) struct GpuInstancing {
  /// Accessor mapping for `TRANSLATION`, `ROTATION`, `SCALE`, and custom attributes.
  attributes : Map[String, Int32]
}

///|
/// `KHR_texture_basisu` extension pointing to a KTX2 image source.
#derive(Eq, Debug)
pub(all) struct BasisuImage {
  source : Int32
}

///|
/// Compression mode for `EXT_meshopt_compression`.
#derive(Eq, Debug)
pub(all) enum MeshoptMode {
  Attributes
  Triangles
  Indices
}

///|
/// Post-decode filter for `EXT_meshopt_compression`.
#derive(Eq, Debug)
pub(all) enum MeshoptFilter {
  None
  Octahedral
  Quaternion
  Exponential
}

///|
/// Decoded metadata of a bufferView's `EXT_meshopt_compression` extension.
#derive(Eq, Debug)
pub(all) struct MeshoptView {
  buffer : Int32
  byte_offset : Int32
  byte_length : Int32
  byte_stride : Int32
  count : Int32
  mode : MeshoptMode
  filter : MeshoptFilter
}

///|
/// Open codec contract for third-party glTF extensions.
///
/// Register implementations when loading or exporting to validate, transform
/// or round-trip custom extension payloads without modifying moongltf.
pub(open) trait ExtensionCodec {
  /// Exact extension name, such as `VRMC_vrm`.
  fn name(Self) -> String
  /// Validate or transform an extension JSON object on load.
  fn decode(Self, @json.Json) -> @json.Json raise GltfError
  /// Emit an extension JSON object on export.
  fn encode(Self, @json.Json) -> @json.Json raise GltfError = _
}

///|
impl ExtensionCodec with fn encode(_self, value) {
  value
}
