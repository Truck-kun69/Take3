shader_type spatial;
render_mode unshaded, blend_sub, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// The hero ring's dark outline (0.13 goal 6): the top decal layer's twin that subtracts, so the ring reads on pale ice. The
// decals add (blend_add), where a dark colour adds nothing. Skips the hero like decal_top.gdshader (the stencil).
stencil_mode read, compare_not_equal, 2;
#include "res://shaders/3d/decal.gdshaderinc"
