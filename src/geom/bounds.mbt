///|
/// Compute the axis-aligned bounding box of every `POSITION` attribute in a mesh.
pub fn mesh_bounds(
  gltf : @spec.Gltf,
  mesh_index : Int32,
) -> @moonmath.Aabb3 raise @spec.GltfError {
  if mesh_index < 0 || mesh_index >= gltf.meshes.length() {
    raise InvalidAccessor("mesh index out of range")
  }
  let mesh = gltf.meshes[mesh_index]
  let mut has_any = false
  let mut min_x : Float = 0.0
  let mut min_y : Float = 0.0
  let mut min_z : Float = 0.0
  let mut max_x : Float = 0.0
  let mut max_y : Float = 0.0
  let mut max_z : Float = 0.0
  for prim in mesh.primitives {
    match prim.attributes.get("POSITION") {
      Some(acc_idx) => {
        let xs = @buffer.read_accessor_f32(gltf, acc_idx)
        let mut i = 0
        while i + 2 < xs.length() {
          let x = xs[i]
          let y = xs[i + 1]
          let z = xs[i + 2]
          if !has_any {
            min_x = x
            min_y = y
            min_z = z
            max_x = x
            max_y = y
            max_z = z
            has_any = true
          } else {
            if x < min_x {
              min_x = x
            }
            if y < min_y {
              min_y = y
            }
            if z < min_z {
              min_z = z
            }
            if x > max_x {
              max_x = x
            }
            if y > max_y {
              max_y = y
            }
            if z > max_z {
              max_z = z
            }
          }
          i = i + 3
        }
      }
      None => ()
    }
  }
  @moonmath.Aabb3::new(
    @moonmath.Vec3::new(min_x, min_y, min_z),
    @moonmath.Vec3::new(max_x, max_y, max_z),
  )
}

///|
/// Build a small self-contained GLB asset: one triangle with PBR material,
/// a skin and a single rotation animation channel.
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
  let gltf : @spec.Gltf = {
    asset: {
      version: "2.0",
      generator: Some("moongltf"),
      copyright: None,
      min_version: None,
    },
    scene: Some(0),
    scenes: [{ name: Some("Main"), nodes: [0], extras: None, }],
    nodes: [
      {
        name: Some("Triangle"),
        mesh: Some(0),
        skin: Some(0),
        camera: None,
        children: [],
        translation: [0.0, 0.0, 0.0],
        rotation: [0.0, 0.0, 0.0, 1.0],
        scale: [1.0, 1.0, 1.0],
        matrix: None,
        weights: [],
        light: None,
        gpu_instancing: None,
        raw_extensions: Map([]),
        extras: None,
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
            targets: [],
            variants: [],
            extras: None,
          },
        ],
        weights: [],
        extras: None,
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
          base_color_info: None,
          metallic_roughness_texture: None,
        },
        double_sided: true,
        alpha_mode: @spec.Opaque,
        alpha_cutoff: 0.5,
        emissive_factor: [0.0, 0.0, 0.0],
        normal_texture: None,
        occlusion_texture: None,
        emissive_texture: None,
        ext: @spec.MaterialExtensions::empty(),
        raw_extensions: Map([]),
        extras: None,
      },
    ],
    skins: [
      {
        name: Some("Skin0"),
        inverse_bind_matrices: None,
        skeleton: None,
        joints: [0],
      },
    ],
    animations: [
      {
        name: Some("Spin"),
        channels: [
          { sampler: 0, target_node: Some(0), target_path: "rotation", },
        ],
        samplers: [{ input: 0, output: 0, interpolation: "LINEAR", }],
      },
    ],
    cameras: [],
    samplers: [],
    textures: [],
    buffer_views: [
      {
        buffer: 0,
        byte_offset: 0,
        byte_length: 36,
        byte_stride: None,
        target: None,
        meshopt: None,
      },
      {
        buffer: 0,
        byte_offset: 36,
        byte_length: 6,
        byte_stride: None,
        target: None,
        meshopt: None,
      },
    ],
    accessors: [
      {
        buffer_view: Some(0),
        byte_offset: 0,
        component_type: 5126,
        normalized: false,
        count: 3,
        accessor_type: "VEC3",
        sparse: None,
        min: [],
        max: [],
      },
      {
        buffer_view: Some(1),
        byte_offset: 0,
        component_type: 5123,
        normalized: false,
        count: 3,
        accessor_type: "SCALAR",
        sparse: None,
        min: [],
        max: [],
      },
    ],
    images: [],
    buffers: [bin],
    extensions_used: [],
    extensions_required: [],
    lights: [],
    material_variants: [],
    raw_extensions: Map([]),
    extras: None,
  }
  @encode.encode_glb(gltf)
}
