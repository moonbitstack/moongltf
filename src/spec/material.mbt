///|
/// Alpha compositing mode of a glTF material.
#derive(Eq, Debug)
pub(all) enum AlphaMode {
  Opaque
  Mask
  Blend
}

///|
/// Reference to a texture binding with optional UV channel and transform.
#derive(Eq, Debug)
pub(all) struct TextureInfo {
  index : Int32
  tex_coord : Int32
  transform : TextureTransform?
}

///|
/// Reference to a tangent-space normal map texture.
#derive(Eq, Debug)
pub(all) struct NormalTextureInfo {
  index : Int32
  tex_coord : Int32
  scale : Double
  transform : TextureTransform?
}

///|
/// Reference to an ambient occlusion texture.
#derive(Eq, Debug)
pub(all) struct OcclusionTextureInfo {
  index : Int32
  tex_coord : Int32
  strength : Double
  transform : TextureTransform?
}

///|
/// `KHR_texture_transform` 2D affine UV transform.
#derive(Eq, Debug)
pub(all) struct TextureTransform {
  offset : Array[Double]
  rotation : Double
  scale : Array[Double]
  tex_coord : Int32?
}

///|
pub fn TextureTransform::identity() -> TextureTransform {
  { offset: [0.0, 0.0], rotation: 0.0, scale: [1.0, 1.0], tex_coord: None, }
}

///|
/// Compute the 3x3 column-major UV transform matrix matching glTF specification.
pub fn TextureTransform::matrix(self : TextureTransform) -> Array[Double] {
  let ox = if self.offset.length() > 0 { self.offset[0] } else { 0.0 }
  let oy = if self.offset.length() > 1 { self.offset[1] } else { 0.0 }
  let sx = if self.scale.length() > 0 { self.scale[0] } else { 1.0 }
  let sy = if self.scale.length() > 1 { self.scale[1] } else { 1.0 }
  let c = @math.cos(self.rotation)
  let s = @math.sin(self.rotation)
  [c * sx, s * sx, 0.0, -s * sy, c * sy, 0.0, ox, oy, 1.0]
}

///|
/// `KHR_materials_clearcoat` clear-coat dielectric layer parameters.
#derive(Eq, Debug)
pub(all) struct Clearcoat {
  factor : Double
  texture : TextureInfo?
  roughness_factor : Double
  roughness_texture : TextureInfo?
  normal_texture : NormalTextureInfo?
}

///|
/// `KHR_materials_transmission` optical transmission parameters.
#derive(Eq, Debug)
pub(all) struct Transmission {
  factor : Double
  texture : TextureInfo?
}

///|
/// `KHR_materials_ior` index of refraction parameter.
#derive(Eq, Debug)
pub(all) struct Ior {
  ior : Double
}

///|
/// `KHR_materials_volume` Beer-Lambert volume absorption parameters.
#derive(Eq, Debug)
pub(all) struct Volume {
  thickness_factor : Double
  thickness_texture : TextureInfo?
  attenuation_distance : Double
  attenuation_color : Array[Double]
}

///|
/// `KHR_materials_sheen` velvet/fabric microfibre sheen parameters.
#derive(Eq, Debug)
pub(all) struct Sheen {
  color_factor : Array[Double]
  color_texture : TextureInfo?
  roughness_factor : Double
  roughness_texture : TextureInfo?
}

///|
/// `KHR_materials_emissive_strength` HDR emissive multiplier.
#derive(Eq, Debug)
pub(all) struct EmissiveStrength {
  strength : Double
}

///|
/// `KHR_materials_anisotropy` brushed-metal anisotropy parameters.
#derive(Eq, Debug)
pub(all) struct Anisotropy {
  strength : Double
  rotation : Double
  texture : TextureInfo?
}

///|
/// `KHR_materials_pbrSpecularGlossiness` legacy specular-glossiness workflow.
#derive(Eq, Debug)
pub(all) struct SpecGloss {
  diffuse_factor : Array[Double]
  diffuse_texture : TextureInfo?
  specular_factor : Array[Double]
  glossiness_factor : Double
  specular_glossiness_texture : TextureInfo?
}

///|
/// One mapping entry from `KHR_materials_variants` on a mesh primitive.
#derive(Eq, Debug)
pub(all) struct MaterialVariantMapping {
  material : Int32
  variants : Array[Int32]
}

///|
/// Named material variant declared at document root (`KHR_materials_variants`).
#derive(Eq, Debug)
pub(all) struct MaterialVariant {
  name : String
}

///|
/// Orthogonal stack of Khronos PBR material extensions.
#derive(Eq, Debug)
pub(all) struct MaterialExtensions {
  unlit : Bool
  spec_gloss : SpecGloss?
  clearcoat : Clearcoat?
  transmission : Transmission?
  ior : Ior?
  volume : Volume?
  sheen : Sheen?
  emissive_strength : EmissiveStrength?
  anisotropy : Anisotropy?
}

///|
pub fn MaterialExtensions::empty() -> MaterialExtensions {
  {
    unlit: false,
    spec_gloss: None,
    clearcoat: None,
    transmission: None,
    ior: None,
    volume: None,
    sheen: None,
    emissive_strength: None,
    anisotropy: None,
  }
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
  /// Optional full base colour texture descriptor (with UV transform).
  base_color_info : TextureInfo?
  /// Optional metallic-roughness texture descriptor.
  metallic_roughness_texture : TextureInfo?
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
  /// Alpha compositing mode (`OPAQUE`, `MASK`, or `BLEND`).
  alpha_mode : AlphaMode
  /// Alpha threshold used when `alpha_mode` is `Mask`.
  alpha_cutoff : Double
  /// Linear RGB emissive factor.
  emissive_factor : Array[Double]
  /// Optional tangent-space normal texture.
  normal_texture : NormalTextureInfo?
  /// Optional ambient occlusion texture.
  occlusion_texture : OcclusionTextureInfo?
  /// Optional emissive texture.
  emissive_texture : TextureInfo?
  /// Typed Khronos material extensions.
  ext : MaterialExtensions
  /// Raw extension JSON objects preserved for round-trip export.
  raw_extensions : Map[String, @json.Json]
  /// User `extras` JSON preserved for round-trip export.
  extras : @json.Json?
}
