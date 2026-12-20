shader_type canvas_item;
render_mode unshaded;
// Linear coverage data from the approved SVG groups, R water G canopy B crystal.
uniform sampler2D layers : filter_linear, repeat_disable;
uniform float clock = 0.0;
void fragment(){
	vec3 mask = texture(layers,UV).rgb;
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec3 col = COLOR.rgb;
	if (mask.g > 0.01) {
		float gust = sin(clock*1.85 + p.x*.009 + p.y*.012);
		float leaves = smoothstep(.06,.38,col.r-col.g);
		vec2 shift = vec2(5.8*gust + 1.4*sin(clock*3.7+p.y*.063),1.9*gust)*leaves;
		vec2 q = UV + shift*TEXTURE_PIXEL_SIZE;
		float cover = texture(layers,q).g;
		col = mix(col,texture(TEXTURE,q).rgb,mask.g*cover);
		col += vec3(.042,.026,.035)*gust*leaves*mask.g;
	}
	if (mask.r > .01) {
		float falls = 1.0-smoothstep(295.,360.,p.y);
		float lane = p.x - .35*max(0.,p.y-430.) + 5.*sin(p.y*.032-clock*3.);
		float flow = p.y*.086-clock*6.7+sin(lane*.14)*.42;
		float ribbon = smoothstep(.58,.99,sin(lane*.18+sin(lane*.07)));
		float flash = smoothstep(.60,1.,sin(flow+lane*.056));
		float ripple = smoothstep(.84,1.,sin(flow*1.4+sin(lane*.046)*1.6));
		float light = mix(ripple*(.15+.28*ribbon),ribbon*(.24+.57*flash),falls);
		col = mix(col,vec3(.88,1.,1.),mask.r*light);
	}
	if (mask.b > .01) {
		float pulse = .5+.5*sin(clock*2.4+p.x*.014);
		float shine = smoothstep(.95,1.,cos((p.y+p.x*.55)*.049+clock*2.4));
		col += vec3(.32,.29,.18)*mask.b*(pulse*.65+shine);
	}
	COLOR.rgb = col;
}
