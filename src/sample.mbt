///|
/// Build a small self-contained GLB asset: one triangle with PBR material,
/// a skin and a single rotation animation channel.
///
/// The payload is produced by `encode_glb` from an in-memory document, so it
/// exercises the full encoder and parser path on every target.
pub fn sample_triangle_glb() -> Bytes {
  let bin_buf = Buffer()
  let verts : Array[Float] = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0]
  for v in verts {
    @fixed.write_f32(bin_buf, v, order=@fixed.Order::Little)
  }
  @fixed.write_u16(bin_buf, 0, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 1, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 2, order=@fixed.Order::Little)
  @fixed.write_u16(bin_buf, 0, order=@fixed.Order::Little)
  let bin = bin_buf.to_bytes()
  let gltf : Gltf = {
    asset: { version: "2.0", generator: Some("moongltf"), },
    scene: Some(0),
    scenes: [{ name: Some("Main"), nodes: [0], }],
    nodes: [
      {
        name: Some("Triangle"),
        mesh: Some(0),
        skin: Some(0),
        children: [],
        translation: [0.0, 0.0, 0.0],
        rotation: [0.0, 0.0, 0.0, 1.0],
        scale: [1.0, 1.0, 1.0],
      },
    ],
    meshes: [
      {
        name: Some("TriMesh"),
        primitives: [
          {
            attributes: Map([("POSITION", 0)]),
            indices: Some(1),
            material: Some(0),
            mode: 4,
          },
        ],
      },
    ],
    materials: [
      {
        name: Some("Mat0"),
        pbr: {
          base_color_factor: [1.0, 0.5, 0.25, 1.0],
          metallic_factor: 0.25,
          roughness_factor: 0.75,
          base_color_texture: None,
        },
        double_sided: true,
      },
    ],
    skins: [{ name: Some("Skin0"), inverse_bind_matrices: None, joints: [0], }],
    animations: [
      {
        name: Some("Spin"),
        channels: [
          { sampler: 0, target_node: Some(0), target_path: "rotation", },
        ],
        samplers: [{ input: 0, output: 0, interpolation: "LINEAR", }],
      },
    ],
    buffer_views: [
      { buffer: 0, byte_offset: 0, byte_length: 36, byte_stride: None, },
      { buffer: 0, byte_offset: 36, byte_length: 6, byte_stride: None, },
    ],
    accessors: [
      {
        buffer_view: Some(0),
        byte_offset: 0,
        component_type: 5126,
        count: 3,
        accessor_type: "VEC3",
      },
      {
        buffer_view: Some(1),
        byte_offset: 0,
        component_type: 5123,
        count: 3,
        accessor_type: "SCALAR",
      },
    ],
    images: [],
    buffers: [bin],
  }
  encode_glb(gltf)
}
