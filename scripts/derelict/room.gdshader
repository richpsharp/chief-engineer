shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float pump;
uniform float power;
uniform float heat;
uniform float water;
uniform vec2 boots;
uniform bool thermal;
uniform bool flying;

float field(vec2 p, vec2 c, vec2 spread) {
	vec2 d = (p-c)/spread;
	return max(0.0,1.0-dot(d,d));
}

void fragment() {
	vec2 p = floor(UV*vec2(480.,258.));
	vec3 base = texture(TEXTURE,UV).rgb;
	float engine = field(p,vec2(112.,63.),vec2(155.,55.));
	float motor = field(p,vec2(364.,92.),vec2(39.,20.));
	float cooler = field(p,vec2(379.,40.),vec2(50.,38.));
	float light = field(p,boots+vec2(0.,-18.),vec2(61.,57.));
	float flicker = pow(max(0.,sin(clock*1.13)),40.)*(0.5+0.5*sin(clock*54.));
	float room = field(p,vec2(225.,115.),vec2(305.,185.));
	float lamp = field(p,vec2(69.,204.),vec2(65.,53.));
	float work = field(p,vec2(396.,7.),vec2(69.,109.)) + field(p,vec2(63.,6.),vec2(98.,102.));
	vec3 col = base*vec3(0.94,0.96,1.0)*(0.76+0.23*room);
	col += base*(light*0.48 + vec3(0.58,0.35,0.12)*lamp + vec3(0.16,0.24,0.21)*work*(1.-0.56*flicker));
	col += base*power*engine*vec3(0.02,0.35,0.43);
	col += vec3(0.38,0.08,0.01)*engine*smoothstep(0.59,1.,heat);
	if (flying) {
		col += vec3(0.11,0.17,0.21)*base*field(p,vec2(mod(clock*122.,740.)-76.,127.),vec2(61.,290.));
	}
	if (thermal) {
		float t = 0.1 + heat*pow(engine,0.4)*0.85 + water*pow(cooler,0.45)*0.7 + 0.26*pump*pow(motor,0.5);
		vec3 cold = mix(vec3(0.025,0.075,0.21),vec3(0.51,0.13,0.54),smoothstep(0.,0.43,t));
		vec3 warm = mix(vec3(0.98,0.27,0.09),vec3(1.,0.88,0.46),smoothstep(0.65,0.95,t));
		col = mix(cold,warm,smoothstep(0.28,0.64,t))*(0.60+dot(base,vec3(0.55)));
	}
	COLOR = vec4(col,1.);
}
