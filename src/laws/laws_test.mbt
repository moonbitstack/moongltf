// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "gltf law invariants" {
  assert_true(@laws.law_glb_align4(0))
  assert_true(@laws.law_glb_align4(5))
  assert_true(@laws.law_glb_total_len(13, 17))
  assert_true(@laws.law_accessor_span(8, 10, 12))
  assert_eq(@laws.law_pbr_clamp(-5), 0)
  assert_eq(@laws.law_pbr_clamp(500), 500)
  assert_eq(@laws.law_pbr_clamp(1500), 1000)
  assert_true(@laws.law_glb_header_len(12))
}
