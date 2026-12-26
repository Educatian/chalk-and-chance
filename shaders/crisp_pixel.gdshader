shader_type canvas_item;
// Pixel art that stays even at any window scale: hard texels with a one-screen-pixel blend at
// their edges. Needs a linear texture filter on the node (scripts/Crisp.gd sets both).
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = UV * size;
	vec2 seam = floor(p + 0.5);
	vec2 w = max(fwidth(p), vec2(0.0001));
	vec2 uv = (seam + clamp((p - seam) / w, -0.5, 0.5)) * TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, flash_color.rgb, flash * flash_color.a);
	COLOR = c * tint;
}
