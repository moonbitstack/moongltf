///|
test "sample_triangle_glb has a valid header and full scene payload" {
  let glb = @moongltf.sample_triangle_glb()
  assert_eq(glb.length() % 4, 0)
  assert_true(glb.length() > 48)
  assert_eq(
    @fixed.read_u32(glb[:], at=0, order=@fixed.Order::Little),
    Some(0x46546C67U),
  )
  assert_eq(@fixed.read_u32(glb[:], at=4, order=@fixed.Order::Little), Some(2U))
  assert_eq(
    @fixed.read_u32(glb[:], at=8, order=@fixed.Order::Little),
    Some(glb.length().reinterpret_as_uint()),
  )
  let json_len = @fixed.read_u32(glb[:], at=12, order=@fixed.Order::Little)
    .unwrap()
    .reinterpret_as_int()
  assert_true(json_len % 4 == 0)
  assert_eq(
    @fixed.read_u32(glb[:], at=16, order=@fixed.Order::Little),
    Some(0x4E4F534AU),
  )
  let bin_pos = 20 + json_len
  assert_eq(
    @fixed.read_u32(glb[:], at=bin_pos + 4, order=@fixed.Order::Little),
    Some(0x004E4942U),
  )

  let gltf = @moongltf.load_glb(glb[:])
  assert_eq(gltf.asset.version, "2.0")
  assert_eq(gltf.asset.generator, Some("moongltf"))
  assert_eq(gltf.scene, Some(0))
  assert_eq(gltf.scenes[0].name, Some("Main"))
  assert_eq(gltf.scenes[0].nodes, [0])
  let node = gltf.nodes[0]
  assert_eq(node.name, Some("Triangle"))
  assert_eq(node.mesh, Some(0))
  assert_eq(node.skin, Some(0))
  assert_eq(node.children, [])
  assert_eq(node.translation, [0.0, 0.0, 0.0])
  assert_eq(node.rotation, [0.0, 0.0, 0.0, 1.0])
  assert_eq(node.scale, [1.0, 1.0, 1.0])
  assert_eq(gltf.meshes[0].name, Some("TriMesh"))
  let prim = gltf.meshes[0].primitives[0]
  assert_eq(prim.attributes.get("POSITION"), Some(0))
  assert_eq(prim.indices, Some(1))
  assert_eq(prim.material, Some(0))
  assert_eq(prim.mode, 4)
  let mat = gltf.materials[0]
  assert_eq(mat.name, Some("Mat0"))
  assert_eq(mat.pbr.base_color_factor, [1.0, 0.5, 0.25, 1.0])
  assert_eq(mat.pbr.metallic_factor, 0.25)
  assert_eq(mat.pbr.roughness_factor, 0.75)
  assert_eq(mat.pbr.base_color_texture, None)
  assert_eq(mat.double_sided, true)
  assert_eq(gltf.skins[0].name, Some("Skin0"))
  assert_eq(gltf.skins[0].joints, [0])
  assert_eq(gltf.skins[0].inverse_bind_matrices, None)
  let clip = gltf.animations[0]
  assert_eq(clip.name, Some("Spin"))
  assert_eq(clip.channels[0].sampler, 0)
  assert_eq(clip.channels[0].target_node, Some(0))
  assert_eq(clip.channels[0].target_path, "rotation")
  assert_eq(clip.samplers[0].input, 0)
  assert_eq(clip.samplers[0].output, 0)
  assert_eq(clip.samplers[0].interpolation, "LINEAR")
  assert_eq(@moongltf.read_accessor_u16(gltf, 1), [0, 1, 2])
}

///|
test "encode_glb round-trips transforms, materials, images and extra buffers" {
  let positions = Buffer()
  for v in [0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0, 3.0, 0.0] {
    @fixed.write_f32(
      positions,
      Float::from_double(v),
      order=@fixed.Order::Little,
    )
  }
  let extra_buf = b"\x01\x02\x03\x04\x05\x06"
  let doc : @moongltf.Gltf = {
    asset: {
      version: "2.0",
      generator: Some("roundtrip"),
      copyright: None,
      min_version: None,
    },
    scene: Some(0),
    scenes: [
      { name: Some("Stage"), nodes: [0], extras: None, },
      { name: None, nodes: [1], extras: None, },
    ],
    nodes: [
      {
        name: Some("Arm"),
        mesh: Some(0),
        skin: Some(0),
        camera: None,
        children: [1],
        translation: [1.5, -2.0, 3.25],
        rotation: [0.0, 0.7071067811865476, 0.0, 0.7071067811865476],
        scale: [2.0, 0.5, 1.5],
        matrix: None,
        weights: [],
        light: None,
        gpu_instancing: None,
        raw_extensions: Map([]),
        extras: None,
      },
      {
        name: None,
        mesh: None,
        skin: None,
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
        name: Some("Wedge"),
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
          {
            attributes: Map([("NORMAL", 1)]),
            indices: None,
            material: None,
            mode: 1,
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
        name: Some("Copper"),
        pbr: {
          base_color_factor: [0.9, 0.4, 0.2, 1.0],
          metallic_factor: 0.8,
          roughness_factor: 0.35,
          base_color_texture: Some(0),
          base_color_info: None,
          metallic_roughness_texture: None,
        },
        double_sided: true,
        alpha_mode: @moongltf.AlphaMode::Opaque,
        alpha_cutoff: 0.5,
        emissive_factor: [0.0, 0.0, 0.0],
        normal_texture: None,
        occlusion_texture: None,
        emissive_texture: None,
        ext: @moongltf.MaterialExtensions::empty(),
        raw_extensions: Map([]),
        extras: None,
      },
    ],
    skins: [
      {
        name: Some("Rig"),
        inverse_bind_matrices: Some(1),
        skeleton: None,
        joints: [0, 1],
      },
    ],
    animations: [
      {
        name: Some("Swing"),
        channels: [
          { sampler: 0, target_node: Some(0), target_path: "rotation", },
          { sampler: 1, target_node: None, target_path: "weights", },
        ],
        samplers: [
          { input: 0, output: 1, interpolation: "STEP", },
          { input: 0, output: 1, interpolation: "CUBICSPLINE", },
        ],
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
        buffer: 1,
        byte_offset: 0,
        byte_length: 6,
        byte_stride: Some(4),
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
        component_type: 5121,
        normalized: false,
        count: 2,
        accessor_type: "VEC2",
        sparse: None,
        min: [],
        max: [],
      },
    ],
    images: [
      {
        name: Some("Swatch"),
        uri: Some("data:image/png;base64,AAAA"),
        mime_type: Some("image/png"),
        buffer_view: None,
      },
      {
        name: Some("Packed"),
        uri: None,
        mime_type: Some("image/png"),
        buffer_view: Some(1),
      },
    ],
    buffers: [positions.to_bytes(), extra_buf],
    extensions_used: [],
    extensions_required: [],
    lights: [],
    material_variants: [],
    raw_extensions: Map([]),
    extras: None,
  }
  let glb = @moongltf.encode_glb(doc)
  assert_eq(glb.length() % 4, 0)
  assert_eq(
    @fixed.read_u32(glb[:], at=8, order=@fixed.Order::Little),
    Some(glb.length().reinterpret_as_uint()),
  )
  let back = @moongltf.load_glb(glb[:])
  assert_eq(back.asset.generator, Some("roundtrip"))
  assert_eq(back.scene, Some(0))
  assert_eq(back.scenes.length(), 2)
  assert_eq(back.scenes[1].nodes, [1])
  let arm = back.nodes[0]
  assert_eq(arm.children, [1])
  assert_eq(arm.translation, [1.5, -2.0, 3.25])
  assert_eq(arm.rotation, [0.0, 0.7071067811865476, 0.0, 0.7071067811865476])
  assert_eq(arm.scale, [2.0, 0.5, 1.5])
  assert_eq(back.nodes[1].mesh, None)
  let wedge = back.meshes[0]
  assert_eq(wedge.primitives[1].indices, None)
  assert_eq(wedge.primitives[1].material, None)
  assert_eq(wedge.primitives[1].mode, 1)
  assert_eq(wedge.primitives[1].attributes.get("NORMAL"), Some(1))
  let copper = back.materials[0].pbr
  assert_eq(copper.base_color_texture, Some(0))
  assert_eq(copper.metallic_factor, 0.8)
  assert_eq(copper.roughness_factor, 0.35)
  assert_eq(back.materials[0].double_sided, true)
  assert_eq(back.skins[0].inverse_bind_matrices, Some(1))
  assert_eq(back.skins[0].joints, [0, 1])
  assert_eq(back.animations[0].channels[1].target_path, "weights")
  assert_eq(back.animations[0].channels[1].target_node, None)
  assert_eq(back.animations[0].samplers[1].interpolation, "CUBICSPLINE")
  assert_eq(back.images.length(), 2)
  assert_eq(back.images[0].uri, Some("data:image/png;base64,AAAA"))
  assert_eq(back.images[0].mime_type, Some("image/png"))
  assert_eq(back.images[1].uri, None)
  assert_eq(back.images[1].buffer_view, Some(1))
  assert_eq(back.buffers.length(), 2)
  assert_eq(back.buffers[0].length(), 36)
  assert_eq(back.buffers[1].length(), 6)
  assert_eq(back.buffers[1][5], b'\x06')
  assert_eq(back.buffer_views[1].byte_stride, Some(4))
  assert_eq(@moongltf.read_accessor_f32(back, 0), [
    0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0, 3.0, 0.0,
  ])
  assert_eq(@moongltf.read_accessor_u16(back, 1), [1, 2, 5, 6])
  assert_eq(@moongltf.read_accessor_u32(back, 1), [1U, 2U, 5U, 6U])
  let json_len = @fixed.read_u32(glb[:], at=12, order=@fixed.Order::Little)
    .unwrap()
    .reinterpret_as_int()
  let json_text = @utf8.decode(glb[20:20 + json_len])
  assert_true(json_text.contains("baseColorTexture"))
  assert_true(json_text.contains("translation"))
  assert_true(json_text.contains("images"))
}

///|
test "encode_glb omits the bin chunk when there is no buffer payload" {
  let doc : @moongltf.Gltf = {
    asset: {
      version: "2.0",
      generator: None,
      copyright: None,
      min_version: None,
    },
    scene: None,
    scenes: [],
    nodes: [],
    meshes: [],
    materials: [],
    skins: [],
    animations: [],
    cameras: [],
    samplers: [],
    textures: [],
    buffer_views: [],
    accessors: [],
    images: [],
    buffers: [],
    extensions_used: [],
    extensions_required: [],
    lights: [],
    material_variants: [],
    raw_extensions: Map([]),
    extras: None,
  }
  let glb = @moongltf.encode_glb(doc)
  assert_eq(glb.length() % 4, 0)
  let json_len = @fixed.read_u32(glb[:], at=12, order=@fixed.Order::Little)
    .unwrap()
    .reinterpret_as_int()
  assert_eq(glb.length(), 20 + json_len)
  let back = @moongltf.load_glb(glb[:])
  assert_eq(back.asset.version, "2.0")
  assert_eq(back.asset.generator, None)
  assert_eq(back.meshes.length(), 0)
  assert_eq(back.buffers.length(), 0)

  let padded : @moongltf.Gltf = { ..doc, buffers: [b"\x01\x02\x03"], }
  let padded_glb = @moongltf.encode_glb(padded)
  assert_eq(padded_glb.length() % 4, 0)
  let padded_back = @moongltf.load_glb(padded_glb[:])
  assert_eq(padded_back.buffers.length(), 1)
  assert_eq(padded_back.buffers[0].length(), 3)
  assert_eq(padded_back.buffers[0][2], b'\x03')
}
