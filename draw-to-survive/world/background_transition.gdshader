shader_type canvas_item;
render_mode unshaded, world_vertex_coords;

uniform sampler2D ruins_pattern : source_color, filter_nearest, repeat_enable;
uniform vec2 transition_x = vec2(1024.0, 1216.0);

varying float world_x;

void vertex() {
	world_x = VERTEX.x;
}

void fragment() {
	float blend = smoothstep(transition_x.x, transition_x.y, world_x);
	COLOR = mix(texture(TEXTURE, UV), texture(ruins_pattern, UV), blend);
}
