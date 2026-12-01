shader_type canvas_item;

uniform float rotate_x : hint_range(0.0, 1.0);
uniform float rotate_y : hint_range(0.0, 1.0);
uniform float rotate_z : hint_range(0.0, 1.0);

uniform vec2 pivot;

void vertex() {
	float r_y = TIME * rotate_y;
	mat3 rotate_matrix_z = mat3(
		vec3(cos(rotate_z * TAU),sin(rotate_z * TAU),0.) ,
		vec3(-sin(rotate_z * TAU),cos(rotate_z * TAU),0.) ,
		vec3(0.,0.,1.)
		);
	mat3 rotate_matrix_x = mat3(
		vec3(1.,0.,0.),
		vec3(0.,cos(rotate_x * TAU),sin(rotate_x * TAU)) ,
		vec3(0.,-sin(rotate_x * TAU),cos(rotate_x * TAU))
		);
	mat3 rotate_matrix_y = mat3(
		vec3(cos(r_y * TAU),0.,-sin(r_y * TAU)) ,
		vec3(0.,1.,0.),
		vec3(sin(r_y * TAU),0.,cos(r_y * TAU))
		);
	
	mat3 result = rotate_matrix_x * rotate_matrix_y * rotate_matrix_z;
	
	//绕轴转 ,减去，乘，再减回来
	vec3 v = vec3(VERTEX , 1.) - vec3(pivot , 1.);
	v = result * v;
	v += vec3(pivot , 1.);
	VERTEX = v.xy;
}
