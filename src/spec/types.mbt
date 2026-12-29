///|
/// Metadata from the top-level `asset` object.
#derive(Eq, Debug)
pub(all) struct Asset {
  /// The glTF specification version the asset was authored against.
  version : String
  /// The tool that wrote the asset, when recorded.
  generator : String?
  /// Optional copyright string.
  copyright : String?
  /// Optional minimum glTF version required.
  min_version : String?
}

///|
/// A named root node list inside a scene.
#derive(Eq, Debug)
pub(all) struct Scene {
  /// Optional display name.
  name : String?
  /// Indices of the root nodes, in draw order.
  nodes : Array[Int32]
  /// User `extras` JSON preserved on round-trip.
  extras : @json.Json?
}

///|
/// Perspective camera parameters.
#derive(Eq, Debug)
pub(all) struct PerspectiveCamera {
  aspect_ratio : Double?
  yfov : Double
  zfar : Double?
  znear : Double
}

///|
/// Orthographic camera parameters.
#derive(Eq, Debug)
pub(all) struct OrthographicCamera {
  xmag : Double
  ymag : Double
  zfar : Double
  znear : Double
}

///|
/// Camera projection definition.
#derive(Eq, Debug)
pub(all) enum CameraKind {
  Perspective(PerspectiveCamera)
  Orthographic(OrthographicCamera)
}

///|
/// A glTF camera definition.
#derive(Eq, Debug)
pub(all) struct Camera {
  name : String?
  kind : CameraKind
}

///|
/// Texture sampler filtering and wrapping state.
#derive(Eq, Debug)
pub(all) struct SamplerSpec {
  name : String?
  mag_filter : Int32?
  min_filter : Int32?
  wrap_s : Int32
  wrap_t : Int32
}

///|
/// A texture referencing an image source, optional sampler and KTX2 fallback.
#derive(Eq, Debug)
pub(all) struct Texture {
  name : String?
  sampler : Int32?
  source : Int32?
  basisu : BasisuImage?
}

///|
/// One entry of the node hierarchy, with its local transform.
#derive(Eq, Debug)
pub(all) struct Node {
  /// Optional display name.
  name : String?
  /// Index of the mesh this node instances.
  mesh : Int32?
  /// Index of the skin deforming this node's mesh.
  skin : Int32?
  /// Index of the camera attached to this node.
  camera : Int32?
  /// Indices of child nodes.
  children : Array[Int32]
  /// Local translation as `[x, y, z]`; defaults to the zero vector.
  translation : Array[Double]
  /// Local rotation quaternion as `[x, y, z, w]`; defaults to identity.
  rotation : Array[Double]
  /// Local scale as `[x, y, z]`; defaults to `[1, 1, 1]`.
  scale : Array[Double]
  /// Optional column-major 4x4 local matrix override.
  matrix : Array[Double]?
  /// Morph target weight overrides.
  weights : Array[Double]
  /// Optional `KHR_lights_punctual` light index attached to this node.
  light : Int32?
  /// Optional `EXT_mesh_gpu_instancing` definition.
  gpu_instancing : GpuInstancing?
  /// Raw extension JSON objects preserved on round-trip.
  raw_extensions : Map[String, @json.Json]
  /// User `extras` JSON preserved on round-trip.
  extras : @json.Json?
}

///|
/// A morph target delta attribute map (`POSITION`, `NORMAL`, `TANGENT`).
#derive(Eq, Debug)
pub(all) struct MorphTarget {
  attributes : Map[String, Int32]
}

///|
/// One drawing primitive of a mesh: attributes, optional indices and topology.
#derive(Eq, Debug)
pub(all) struct Primitive {
  /// Semantic name to accessor index, such as `POSITION` or `NORMAL`.
  attributes : Map[String, Int32]
  /// Accessor holding the index buffer, when indexed drawing is used.
  indices : Int32?
  /// Material index applied to this primitive.
  material : Int32?
  /// Topology mode; `4` is `TRIANGLES`, the glTF default.
  mode : Int32
  /// Morph target attribute maps.
  targets : Array[MorphTarget]
  /// `KHR_materials_variants` mappings for this primitive.
  variants : Array[MaterialVariantMapping]
  /// User `extras` JSON preserved on round-trip.
  extras : @json.Json?
}

///|
/// A renderable mesh made of one or more primitives.
#derive(Eq, Debug)
pub(all) struct Mesh {
  /// Optional display name.
  name : String?
  /// The primitives that make up the mesh.
  primitives : Array[Primitive]
  /// Default morph target weights.
  weights : Array[Double]
  /// User `extras` JSON preserved on round-trip.
  extras : @json.Json?
}

///|
/// A skin binding glTF nodes to a skeleton of joint nodes.
#derive(Eq, Debug)
pub(all) struct Skin {
  /// Optional display name.
  name : String?
  /// Accessor holding the inverse bind matrices, one `MAT4` per joint.
  inverse_bind_matrices : Int32?
  /// Optional root skeleton node index.
  skeleton : Int32?
  /// Node indices that form the joints of the skin.
  joints : Array[Int32]
}

///|
/// A channel routing one animation sampler to a node property.
#derive(Eq, Debug)
pub(all) struct AnimationChannel {
  /// Index into the owning clip's `samplers`.
  sampler : Int32
  /// Node whose property is animated.
  target_node : Int32?
  /// Animated property: `translation`, `rotation`, `scale` or `weights`.
  target_path : String
}

///|
/// A sampler pairing keyframe times with output values.
#derive(Eq, Debug)
pub(all) struct AnimationSampler {
  /// Accessor holding the keyframe times in seconds.
  input : Int32
  /// Accessor holding the animated values.
  output : Int32
  /// Interpolation rule: `LINEAR`, `STEP` or `CUBICSPLINE`.
  interpolation : String
}

///|
/// A collection of animation channels and their samplers.
#derive(Eq, Debug)
pub(all) struct AnimationClip {
  /// Optional display name.
  name : String?
  /// Channels that drive node properties.
  channels : Array[AnimationChannel]
  /// Samplers referenced by the channels.
  samplers : Array[AnimationSampler]
}

///|
/// A slice of one binary buffer.
#derive(Eq, Debug)
pub(all) struct BufferView {
  /// Index of the backing buffer.
  buffer : Int32
  /// Byte offset from the start of the buffer.
  byte_offset : Int32
  /// Length of the slice in bytes.
  byte_length : Int32
  /// Optional byte stride between consecutive elements.
  byte_stride : Int32?
  /// Optional GPU target hint (`34962` ARRAY_BUFFER, `34963` ELEMENT_ARRAY_BUFFER).
  target : Int32?
  /// Optional `EXT_meshopt_compression` metadata.
  meshopt : MeshoptView?
}

///|
/// Sparse accessor index buffer descriptor.
#derive(Eq, Debug)
pub(all) struct SparseIndices {
  buffer_view : Int32
  byte_offset : Int32
  component_type : Int32
}

///|
/// Sparse accessor replacement value buffer descriptor.
#derive(Eq, Debug)
pub(all) struct SparseValues {
  buffer_view : Int32
  byte_offset : Int32
}

///|
/// Sparse accessor overlay (`glTF 2.0 §3.6.2.3`).
#derive(Eq, Debug)
pub(all) struct SparseAccessor {
  count : Int32
  indices : SparseIndices
  values : SparseValues
}

///|
/// A typed view over a bufferView.
#derive(Eq, Debug)
pub(all) struct Accessor {
  /// BufferView holding the storage, when present.
  buffer_view : Int32?
  /// Byte offset inside the bufferView.
  byte_offset : Int32
  /// glTF component type code, such as `5126` for `FLOAT`.
  component_type : Int32
  /// Whether integer components are normalized into `[-1, 1]` or `[0, 1]`.
  normalized : Bool
  /// Number of elements in the accessor.
  count : Int32
  /// Element shape: `SCALAR`, `VEC2`, `VEC3`, `VEC4`, `MAT2`, `MAT3` or `MAT4`.
  accessor_type : String
  /// Optional sparse override descriptor.
  sparse : SparseAccessor?
  /// Optional declared per-component minimum bounds.
  min : Array[Double]
  /// Optional declared per-component maximum bounds.
  max : Array[Double]
}

///|
/// An image referenced by URI, by bufferView or by an embedded data URI.
#derive(Eq, Debug)
pub(all) struct GltfImage {
  /// Optional display name.
  name : String?
  /// External URI or `data:` URI holding the encoded image.
  uri : String?
  /// Media type of the image, for example `image/png`.
  mime_type : String?
  /// BufferView holding the encoded image bytes.
  buffer_view : Int32?
}

///|
/// A parsed glTF 2.0 document, together with its decoded buffer payloads.
#derive(Eq, Debug)
pub(all) struct Gltf {
  /// Asset metadata.
  asset : Asset
  /// Index of the default scene in `scenes`.
  scene : Int32?
  /// Scenes defined by the document.
  scenes : Array[Scene]
  /// Nodes of the scene graph.
  nodes : Array[Node]
  /// Meshes and their primitives.
  meshes : Array[Mesh]
  /// Materials.
  materials : Array[Material]
  /// Skins.
  skins : Array[Skin]
  /// Animation clips.
  animations : Array[AnimationClip]
  /// Cameras.
  cameras : Array[Camera]
  /// Texture samplers.
  samplers : Array[SamplerSpec]
  /// Textures.
  textures : Array[Texture]
  /// Buffer slices.
  buffer_views : Array[BufferView]
  /// Typed accessors.
  accessors : Array[Accessor]
  /// Images.
  images : Array[GltfImage]
  /// Decoded binary buffers; buffer 0 carries the GLB BIN chunk when present.
  buffers : Array[Bytes]
  /// Declared `extensionsUsed`.
  extensions_used : Array[String]
  /// Declared `extensionsRequired`.
  extensions_required : Array[String]
  /// `KHR_lights_punctual` lights table.
  lights : Array[PunctualLight]
  /// `KHR_materials_variants` names table.
  material_variants : Array[MaterialVariant]
  /// Raw top-level extension objects preserved for round-trip export.
  raw_extensions : Map[String, @json.Json]
  /// Top-level `extras` JSON preserved for round-trip export.
  extras : @json.Json?
}
