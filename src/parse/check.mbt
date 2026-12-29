///|
fn check_table_limit(
  len : Int32,
  limits : @spec.Limits,
  name : String,
) -> Unit raise @spec.GltfError {
  if len > limits.max_table_entries {
    raise Exceeded(name + " exceeds max_table_entries")
  }
}

///|
fn check_idx(
  idx : Int32?,
  limit : Int32,
  label : String,
) -> Unit raise @spec.GltfError {
  match idx {
    Some(i) =>
      if i < 0 || i >= limit {
        raise InvalidAsset(label + " index out of range")
      }
    None => ()
  }
}

///|
fn validate_hierarchy(
  nodes : Array[@spec.Node],
  limits : @spec.Limits,
) -> Unit raise @spec.GltfError {
  let n = nodes.length()
  let state : FixedArray[Int32] = FixedArray::make(n, 0)
  fn dfs(i : Int32, depth : Int32) -> Unit raise @spec.GltfError {
    if depth > limits.max_node_depth {
      raise Exceeded("node hierarchy exceeds max_node_depth")
    }
    if state[i] == 1 {
      raise InvalidAsset("cycle detected in node hierarchy")
    }
    if state[i] == 2 {
      return
    }
    state[i] = 1
    for c in nodes[i].children {
      if c < 0 || c >= n {
        raise InvalidAsset("child node index out of range")
      }
      dfs(c, depth + 1)
    }
    state[i] = 2
  }
  for i = 0; i < n; i = i + 1 {
    if state[i] == 0 {
      dfs(i, 0)
    }
  }
}

///|
/// Validate all cross-table indices, hierarchy acyclicity and `Limits` quotas.
pub fn validate_gltf(
  gltf : @spec.Gltf,
  limits~ : @spec.Limits = @spec.limits,
) -> Unit raise @spec.GltfError {
  check_idx(gltf.scene, gltf.scenes.length(), "scene")
  for s in gltf.scenes {
    for ni in s.nodes {
      check_idx(Some(ni), gltf.nodes.length(), "scene.nodes")
    }
  }
  validate_hierarchy(gltf.nodes, limits)
  for nd in gltf.nodes {
    check_idx(nd.mesh, gltf.meshes.length(), "node.mesh")
    check_idx(nd.skin, gltf.skins.length(), "node.skin")
    check_idx(nd.camera, gltf.cameras.length(), "node.camera")
    check_idx(nd.light, gltf.lights.length(), "node.light")
  }
  for mesh in gltf.meshes {
    for prim in mesh.primitives {
      for _, acc_idx in prim.attributes {
        check_idx(Some(acc_idx), gltf.accessors.length(), "primitive.attribute")
      }
      check_idx(prim.indices, gltf.accessors.length(), "primitive.indices")
      check_idx(prim.material, gltf.materials.length(), "primitive.material")
      for vt in prim.variants {
        check_idx(
          Some(vt.material),
          gltf.materials.length(),
          "variant.material",
        )
        for vi in vt.variants {
          check_idx(Some(vi), gltf.material_variants.length(), "variant.index")
        }
      }
    }
  }
  for sk in gltf.skins {
    check_idx(
      sk.inverse_bind_matrices,
      gltf.accessors.length(),
      "skin.inverseBindMatrices",
    )
    check_idx(sk.skeleton, gltf.nodes.length(), "skin.skeleton")
    for j in sk.joints {
      check_idx(Some(j), gltf.nodes.length(), "skin.joints")
    }
  }
  for bv in gltf.buffer_views {
    if bv.meshopt is None {
      check_idx(Some(bv.buffer), gltf.buffers.length(), "bufferView.buffer")
    }
  }
  for acc in gltf.accessors {
    check_idx(
      acc.buffer_view,
      gltf.buffer_views.length(),
      "accessor.bufferView",
    )
    if acc.count > limits.max_accessor_count {
      raise Exceeded("accessor count exceeds max_accessor_count")
    }
  }
}
