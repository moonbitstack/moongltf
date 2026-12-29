///|
fn parse_nodes(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Node] raise @spec.GltfError {
  let nodes : Array[@spec.Node] = []
  match @moonjson.get_array(root, "nodes") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "nodes")
      for x in xs {
        let mut light : Int32? = None
        let mut gpu_instancing : @spec.GpuInstancing? = None
        let raw_ext : Map[String, @json.Json] = Map([])
        match @moonjson.get_object(x, "extensions") {
          Some(exts) =>
            for k, v in exts {
              raw_ext[k] = v
              if k == "KHR_lights_punctual" {
                light = @moonjson.get_int(v, "light")
              } else if k == "EXT_mesh_gpu_instancing" {
                let attrs : Map[String, Int32] = Map([])
                match @moonjson.get_object(v, "attributes") {
                  Some(ao) =>
                    for ak, av in ao {
                      match @moonjson.as_int(av) {
                        Some(ai) => attrs[ak] = ai
                        None => ()
                      }
                    }
                  None => ()
                }
                gpu_instancing = Some({ attributes: attrs, })
              }
            }
          None => ()
        }
        let matrix = match @moonjson.get_array(x, "matrix") {
          Some(ms) => Some(json_double_array(Some(ms), []))
          None => None
        }
        nodes.push({
          name: @moonjson.get_string(x, "name"),
          mesh: @moonjson.get_int(x, "mesh"),
          skin: @moonjson.get_int(x, "skin"),
          camera: @moonjson.get_int(x, "camera"),
          children: json_int_array(@moonjson.get_array(x, "children")),
          translation: json_double_array(
            @moonjson.get_array(x, "translation"),
            [0.0, 0.0, 0.0],
          ),
          rotation: json_double_array(@moonjson.get_array(x, "rotation"), [
            0.0, 0.0, 0.0, 1.0,
          ]),
          scale: json_double_array(@moonjson.get_array(x, "scale"), [
            1.0, 1.0, 1.0,
          ]),
          matrix,
          weights: json_double_array(@moonjson.get_array(x, "weights"), []),
          light,
          gpu_instancing,
          raw_extensions: raw_ext,
          extras: @moonjson.as_object(x).bind(fn(o) { o.get("extras") }),
        })
      }
    }
    None => ()
  }
  nodes
}

///|
fn parse_meshes(
  root : @json.Json,
  limits : @spec.Limits,
) -> Array[@spec.Mesh] raise @spec.GltfError {
  let meshes : Array[@spec.Mesh] = []
  match @moonjson.get_array(root, "meshes") {
    Some(xs) => {
      check_table_limit(xs.length(), limits, "meshes")
      for m in xs {
        let prims : Array[@spec.Primitive] = []
        match @moonjson.get_array(m, "primitives") {
          Some(ps) =>
            for p in ps {
              let attrs : Map[String, Int32] = Map([])
              match @moonjson.get_object(p, "attributes") {
                Some(obj) =>
                  for k, v in obj {
                    match @moonjson.as_int(v) {
                      Some(idx) => attrs[k] = idx
                      None => ()
                    }
                  }
                None => ()
              }
              let targets : Array[@spec.MorphTarget] = []
              match @moonjson.get_array(p, "targets") {
                Some(ts) =>
                  for t in ts {
                    let tattrs : Map[String, Int32] = Map([])
                    match @moonjson.as_object(t) {
                      Some(to) =>
                        for tk, tv in to {
                          match @moonjson.as_int(tv) {
                            Some(ti) => tattrs[tk] = ti
                            None => ()
                          }
                        }
                      None => ()
                    }
                    targets.push({ attributes: tattrs, })
                  }
                None => ()
              }
              let variants : Array[@spec.MaterialVariantMapping] = []
              match @moonjson.get_object(p, "extensions") {
                Some(exts) =>
                  match exts.get("KHR_materials_variants") {
                    Some(ve) =>
                      match @moonjson.get_array(ve, "mappings") {
                        Some(ms) =>
                          for mp in ms {
                            match @moonjson.get_int(mp, "material") {
                              Some(mat_idx) =>
                                variants.push({
                                  material: mat_idx,
                                  variants: json_int_array(
                                    @moonjson.get_array(mp, "variants"),
                                  ),
                                })
                              None => ()
                            }
                          }
                        None => ()
                      }
                    None => ()
                  }
                None => ()
              }
              prims.push({
                attributes: attrs,
                indices: @moonjson.get_int(p, "indices"),
                material: @moonjson.get_int(p, "material"),
                mode: @moonjson.get_int(p, "mode").unwrap_or(4),
                targets,
                variants,
                extras: @moonjson.as_object(p).bind(fn(o) { o.get("extras") }),
              })
            }
          None => ()
        }
        meshes.push({
          name: @moonjson.get_string(m, "name"),
          primitives: prims,
          weights: json_double_array(@moonjson.get_array(m, "weights"), []),
          extras: @moonjson.as_object(m).bind(fn(o) { o.get("extras") }),
        })
      }
    }
    None => ()
  }
  meshes
}
