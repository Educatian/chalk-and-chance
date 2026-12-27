shader_type canvas_item;
// Round opening with a stepped, pixel-grid edge. open: 0 closed .. 1 fully clear.
uniform float open = 0.0;
uniform vec2 centre = vec2(480.0, 230.0);
uniform vec2 area = vec2(960.0, 540.0);
uniform float ring = 10.0;
uniform vec4 rim : source_color = vec4(1.0, 0.97, 0.86, 1.0);
void fragment() {
	vec2 p = floor(UV * area / 4.0) * 4.0;
	float r = distance(p, centre);
	float edge = open * (length(area) * 0.72);
	if (r < edge - ring) { discard; }
	if (r < edge) { COLOR = rim; }
}
