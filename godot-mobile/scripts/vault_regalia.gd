extends RefCounted
## Paint the emblem in the bind pose. Using the original positions for UV2
## lets the pattern follow a skinned tabard instead of sliding over the cloth.
## The imported mesh, skeleton, clips and other characters remain untouched.
const SURCOAT:=1
const BOSS:=2

static func prepare(mi:MeshInstance3D,part:String,gear:String)->int:
	var cloth:=part=="garment-tabard" and gear.is_empty()
	var shield:=gear=="shield" and part=="shield"
	var band:=gear=="" and part in ["garment-pauldrons","garment-vambraces","garment-harness","garment-armour","garment-bracers","garment-hair","garment-greaves","garment-arm-wraps"]
	if not cloth and not shield and not band:return 0
	var old:=mi.mesh as ArrayMesh
	if old==null or old.get_surface_count()!=1 or old.get_blend_shape_count()!=0:return 0
	if old.has_meta(&"regalia"):return int(old.get_meta(&"regalia"))
	if old.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return 0
	if mi.get_surface_override_material(0)!=null:return 0
	var layout:=old.surface_get_format(0)
	if layout&Mesh.ARRAY_FORMAT_TEX_UV2 or not (layout&Mesh.ARRAY_FORMAT_COLOR):return 0
	var a:=old.surface_get_arrays(0)
	var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	if vertices.is_empty() or vertices.size()>6000:return 0
	# Animated bounds include the entire rig on some imports.
	var bounds:=AABB(vertices[0],Vector3.ZERO)
	for v in vertices:bounds=bounds.expand(v)
	if bounds.size.x<.01 or bounds.size.y<.01:return 0
	var aspect:=bounds.size.y/bounds.size.x
	if shield and (absf(aspect-1.)>.05 or bounds.size.z>bounds.size.x*.35):return 0
	if cloth and (aspect<1.51 or aspect>3.5):return 0
	var uv:=PackedVector2Array()
	uv.resize(vertices.size())
	for i in vertices.size():
		var p:=vertices[i]-bounds.position
		uv[i]=Vector2(p.x/bounds.size.x,p.y/bounds.size.y)
	a[Mesh.ARRAY_TEX_UV2]=uv
	var painted:=ArrayMesh.new()
	painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},layout&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	if painted.get_surface_count()!=1:return 0
	painted.surface_set_material(0,old.surface_get_material(0))
	painted.surface_set_name(0,old.surface_get_name(0))
	var design:=3 if band else (SURCOAT if cloth else BOSS)
	painted.set_meta(&"regalia",design)
	mi.mesh=painted
	return design

# Tints affect the hero instance only. No shared mesh or monster material
# gets recoloured. Keep the horns and the eyes in their original range.
static func dress(material:ShaderMaterial,body:String,part:String,hunter:bool)->void:
	var pigment:=Vector4.ZERO
	if hunter:
		match part:
			"garment-tabard","garment-cape":pigment=Vector4(.021,.231,.143,.949)
			"garment-armour":
				pigment=Vector4(.22,.076,.034,.853)
				material.set_shader_parameter("steel",.092)
			"garment-gauntlets","garment-belt","garment-boots":
				pigment=Vector4(.241,.092,.043,.77)
				material.set_shader_parameter("steel",.12)
			"garment-hair":pigment=Vector4(.604,.294,.082,.712)
	elif body.begins_with("drac_"):
		match part:
			"garment-tabard":pigment=Vector4(.163,.056,.411,.986)
			"garment-breastplate","garment-greaves","garment-tassets":
				pigment=Vector4(.036,.203,.368,.896)
				material.set_shader_parameter("steel",.613)
			"garment-pauldrons","garment-vambraces":
				pigment=Vector4(.209,.287,.372,.747)
				material.set_shader_parameter("steel",.789)
				material.set_shader_parameter("enamel",1.)
			"body":material.set_shader_parameter("scales",1.)
	elif body=="minotaur":
		match part:
			"body":material.set_shader_parameter("russet",1.)
			"garment-mane":pigment=Vector4(.258,.061,.011,.625)
			"garment-loincloth":pigment=Vector4(.72,.057,.031,.86)
			"garment-harness","garment-bracers":pigment=Vector4(.42,.161,.045,.59)
			"garment-nose-ring":
				pigment=Vector4(.97,.584,.116,1.)
				material.set_shader_parameter("enamel",1.)
	elif body=="tengu":
		match part:
			"garment-tabard":pigment=Vector4(.035,.272,.549,.927)
			"garment-robe","garment-hood","garment-cape":pigment=Vector4(.048,.075,.179,.93)
			"garment-charms","garment-necklace","garment-belt","garment-arm-wraps":
				pigment=Vector4(.513,.238,.067,.784)
				material.set_shader_parameter("enamel",1.)
	if pigment.w>.0:material.set_shader_parameter("thread_dye",pigment)


## Flat rings share one mesh across the monster pool. Broken sectors leave
## the contact shadow visible. The larger inwards arrows are selection only.
static func marker(selected:bool)->ArrayMesh:
	var points:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for quadrant in 4:
		var a:=PI*.5*quadrant
		var d:=Vector3(cos(a),0.,sin(a))
		var side:=Vector3(-d.z,0.,d.x)
		var gap:=.17 if selected else .088
		var arc:=PI*.5-2.*gap
		for j in 12:
			var start:=a+gap+arc*j/12.
			var end:=start+arc/12.
			var v:=Vector3(cos(start),0.,sin(start))
			var u:=Vector3(cos(end),0.,sin(end))
			var inner:=.485 if selected else .472
			var outer:=.542 if selected else .527
			var i:=points.size()
			points.append_array(PackedVector3Array([v*inner,v*outer,u*outer,u*inner]))
			indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
			if selected and j in [0,1,2,9,10,11]:
				i=points.size()
				points.append_array(PackedVector3Array([v*.572,v*.593,u*.593,u*.572]))
				indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
		var k:=points.size()
		var h:=.089 if selected else .041
		var outer_tip:=.655 if selected else .588
		points.append_array(PackedVector3Array([d*(.372 if selected else .424),d*.543-side*h,d*outer_tip,d*.543+side*h]))
		indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

# Keep a single shader pair so invisibility and damage flashes always work.
const INLAY:="""
uniform float livery = 0.;
uniform float enamel = 0.;
uniform float complexion = 0.;

float star_stamp(vec2 p) {
	vec2 d=abs(p);
	vec2 q=abs(vec2(p.x+p.y,p.x-p.y))*.7071;
	float long_ray=max(d.x,d.y)+min(d.x,d.y)*3.42;
	float small_ray=(max(q.x,q.y)+min(q.x,q.y)*2.79)*1.33;
	float shape=min(long_ray,small_ray);
	float width=clamp(fwidth(shape)*.57,.018,.38);
	return 1.-smoothstep(1.-width,1.+width,shape);
}

float inlay(vec2 coord) {
	vec2 p=(coord-.5)*2.;
	float w=clamp(fwidth(p.x)+fwidth(p.y),.015,.365);
	if(livery<1.5) {
		float chest=star_stamp(vec2(p.x*1.67,(coord.y-.784)*7.95));
		float edge=abs(p.x)*.106;
		float hem=abs(coord.y-.069-edge);
		float trim=1.-smoothstep(.016,.028+w*.044,hem);
		float piping=1.-smoothstep(.008,.016+w*.046,abs(hem-.061));
		float line=1.-smoothstep(.032,.047+w*.23,abs(abs(p.x)-.865));
		return max(chest,max(line*.41,trim*.74+piping*.36));
	}
	float r=length(p);
	float rim=1.-smoothstep(.018,.034+w*.36,abs(r-.853));
	float band=1.-smoothstep(.013,.028+w*.24,abs(r-.34));
	float compass=star_stamp(p*1.33)*smoothstep(.213,.35,r);
	float rolled=clamp(.62+dot(p,vec2(.62,.9)),.29,.94);
	return max(rim*.89,max(compass*rolled,band*.77));
}
"""

