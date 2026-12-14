///|
fn main {
  let glb = @moongltf.sample_triangle_glb()
  try {
    let gltf = @moongltf.load_glb(glb[:])
    let pos = @moongltf.read_accessor_f32(gltf, 0)
    let idx = @moongltf.read_accessor_u16(gltf, 1)
    let bounds = @moongltf.mesh_bounds(gltf, 0)
    println(
      "01-load-triangle OK: glb=\{glb.length()}B, verts=\{pos.length() / 3}, idx=\{idx.length()}, max=\{bounds.max}",
    )
  } catch {
    _ => println("load_glb error")
  }
}
