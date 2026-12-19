// The ground decals' body, shared by decal.gdshader (depth-tested) and decal_top.gdshader (hostile zones, drawn
// over the bodies and props standing in them).
// Ground-plane effect quad (unit quad lying on the ground, scaled by the instance). Instance
// uniforms choose the shape:  kind 0 telegraph circle, 1 ring/annulus, 2 line, 3 cone, 4 shockwave ring,
// 5 soft glow disc, 6 rune circle (shrines, altars, breaches).
instance uniform vec4 col : source_color = vec4(1.0, 0.3, 0.3, 0.6);
instance uniform float kind = 0.0;
instance uniform float prog = 0.0;       // telegraph fill 0..1, ring expansion 0..1
instance uniform float inner = 0.0;      // ring inner radius fraction, cone half-angle (radians)
instance uniform float hatch = 0.0;
instance uniform float gap = 0.0;        // ring / disc: half-angle (radians) of a gap around local +x left clear (the closing seal; a disc's from r inner)
instance uniform float calm = 0.0;       // 1: no pulse (the reduce-flashing option)
instance uniform float fill_k = 1.0;     // kind 0: scales its fill alone, not its edge or hatching (FX3D.HOSTILE_FILL_K on a hostile disc)
uniform float time = 0.0;
#include "res://shaders/3d/terrain_h.gdshaderinc"
void vertex() {
	// each corner drapes onto the terrain (telegraphs and rings follow hills, and lie on any liquid's surface or its ice)
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += lift(mat3(MODEL_MATRIX), tzone(w.xz) + 0.5);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = 0.0;
	float pulse = mix(0.6 + 0.4 * sin(time * 10.0), 0.8, calm);
	if (kind < 0.5) {
		float edge = smoothstep(0.9, 0.97, r) * smoothstep(1.0, 0.97, r);
		float fill = (step(r, prog) * 0.55 + 0.18) * fill_k;
		a = (r < 1.0 ? fill : 0.0) + edge * (1.4 + pulse * step(0.8, prog));
		if (hatch > 0.5 && r < 1.0) a += step(0.5, fract((p.x + p.y) * 6.0 + time)) * 0.25;
		if (gap > 0.0) {
			// the closing seal's slam: the gap stays clear from r inner out, with bright edges along its sides
			float ga = abs(atan(p.y, p.x));
			float outer = step(inner, r) * step(r, 1.0);
			a = a * (1.0 - step(ga, gap) * outer) + outer * smoothstep(0.03, 0.0, abs(ga - gap) * r) * 1.8;
		}
	} else if (kind < 1.5) {
		float band = step(inner, r) * step(r, 1.0);
		float rim = smoothstep(0.02, 0.0, abs(r - inner)) * 1.5;
		if (gap > 0.0) {
			// the closing seal: no band or rim inside the gap, an outer rim too, and bright edges along the gap's sides
			float ga = abs(atan(p.y, p.x));
			float open = step(ga, gap);
			rim = (rim + smoothstep(0.012, 0.0, abs(r - 1.0)) * 1.2) * (1.0 - open) + band * smoothstep(0.03, 0.0, abs(ga - gap) * r) * 1.8;
			band *= 1.0 - open;
		}
		a = band * (0.25 + 0.5 * step(0.999, prog) * pulse) + rim;
	} else if (kind < 2.5) {
		float side = abs(p.y);
		a = step(side, 1.0) * (0.3 + 0.45 * step(UV.x, prog)) + smoothstep(0.12, 0.0, abs(side - 0.92)) * 1.2;
	} else if (kind < 3.5) {
		float ang = abs(atan(p.y, p.x));
		a = step(r, 1.0) * step(ang, inner) * (0.3 + 0.45 * step(r, prog));
	} else if (kind < 4.5) {
		float rr = prog;
		// a rim with a faint wash inside: the old 25% additive fill stacked into opaque discs when a
		// reaction cascade fired a dozen shockwaves at once
		a = smoothstep(0.09, 0.0, abs(r - rr)) * (1.0 - prog) * 2.2 + step(r, rr) * (1.0 - prog) * 0.06;
	} else if (kind < 5.5) {
		a = smoothstep(1.0, 0.0, r) * 0.8;
	} else {
		float ang = atan(p.y, p.x);
		float ring = smoothstep(0.04, 0.0, abs(r - 0.9)) + smoothstep(0.03, 0.0, abs(r - 0.7));
		float runes = step(0.7, r) * step(r, 0.9) * step(0.6, fract(ang * 6.0 / 6.283 * 8.0 + time * 0.2));
		a = (ring * 1.4 + runes * 0.5) * (0.7 + 0.3 * sin(time * 3.0));
	}
	ALBEDO = col.rgb * 2.0;
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
