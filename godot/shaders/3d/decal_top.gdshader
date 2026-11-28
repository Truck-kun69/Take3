shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// Never over the hero: the stencil test skips HeroRig.XRAY_REF (2), written by the hero where it is drawn and by its
// x-ray pass where it is hidden. Without it a slam on the hero repainted 84-97% of the hero's pixels (mean 14-33 dE00)
// and dropped the hero's contrast with its surround from 10-40 to 5-19 dE00 (5 frozen fights); with it 12-17% (mean 1.5-3.1).
stencil_mode read, compare_not_equal, 2;
// Hostile telegraphs (FX3D._decals): the ground decal without a depth test, so the bodies and props standing in a
// zone no longer cover it. Depth-tested, a slam on the hero changed 71-74% of its area (26-29% lay under foes), a
// slam beside trees 36-48%, a dash-cleave line through the pack 61-77%; drawn over them, 91-100%.
#include "res://shaders/3d/decal.gdshaderinc"
