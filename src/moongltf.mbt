///|
/// What can go wrong while framing, parsing or reading a glTF 2.0 asset.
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
}

///|
/// Metadata from the top-level `asset` object.
#derive(Eq, Debug)
pub(all) struct Asset {
  /// The glTF specification version the asset was authored against.
  version : String
  /// The tool that wrote the asset, when recorded.
  generator : String?
}

///|
/// A named root node list inside a scene.
#derive(Eq, Debug)
pub(all) struct Scene {
  /// Optional display name.
  name : String?
  /// Indices of the root nodes, in draw order.
  nodes : Array[Int32]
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
  /// Indices of child nodes.
  children : Array[Int32]
  /// Local translation as `[x, y, z]`; defaults to the zero vector.
  translation : Array[Double]
  /// Local rotation quaternion as `[x, y, z, w]`; defaults to identity.
  rotation : Array[Double]
  /// Local scale as `[x, y, z]`; defaults to `[1, 1, 1]`.
  scale : Array[Double]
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
}

///|
/// A renderable mesh made of one or more primitives.
#derive(Eq, Debug)
pub(all) struct Mesh {
  /// Optional display name.
  name : String?
  /// The primitives that make up the mesh.
  primitives : Array[Primitive]
}

///|
/// The metallic-roughness parameter block of the core PBR material model.
#derive(Eq, Debug)
pub(all) struct PbrMetallicRoughness {
  /// Linear RGBA base colour factor; defaults to opaque white.
  base_color_factor : Array[Double]
  /// Metalness in `[0, 1]`; defaults to `1.0`.
  metallic_factor : Double
  /// Perceptual roughness in `[0, 1]`; defaults to `1.0`.
  roughness_factor : Double
  /// Index of the base colour texture, when bound.
  base_color_texture : Int32?
}

///|
/// A material definition.
#derive(Eq, Debug)
pub(all) struct Material {
  /// Optional display name.
  name : String?
  /// Core metallic-roughness parameters.
  pbr : PbrMetallicRoughness
  /// Whether back faces are rendered as well.
  double_sided : Bool
}

///|
/// A skin binding glTF nodes to a skeleton of joint nodes.
#derive(Eq, Debug)
pub(all) struct Skin {
  /// Optional display name.
  name : String?
  /// Accessor holding the inverse bind matrices, one `MAT4` per joint.
  inverse_bind_matrices : Int32?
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
  /// Number of elements in the accessor.
  count : Int32
  /// Element shape: `SCALAR`, `VEC2`, `VEC3`, `VEC4`, `MAT2`, `MAT3` or `MAT4`.
  accessor_type : String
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
  /// Buffer slices.
  buffer_views : Array[BufferView]
  /// Typed accessors.
  accessors : Array[Accessor]
  /// Images.
  images : Array[GltfImage]
  /// Decoded binary buffers; buffer 0 carries the GLB BIN chunk when present.
  buffers : Array[Bytes]
}
