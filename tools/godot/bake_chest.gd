extends SceneTree
## Build the chest models offline. From the repository root run
## godot --path godot --script "$PWD/tools/godot/bake_chest.gd"
## Lid and key origins are the pivots used by motion/trunk.gd.
const D := Vector3.RIGHT
const U := Vector3.UP
const Z := Vector3.BACK

var mesh_builder: SurfaceTool
var tier := 0
var ink := Color("#321a2e")
var trim: Color
var board: Color
var accent: Color
var jewel: Color


func _initialize() -> void:
	# The headless dummy renderer returns a MultiMesh with an empty transform buffer.
	if DisplayServer.get_name() == "headless":
		push_error("A rendering display is required to bake the coin pile")
		quit(1)
		return
	var tiers := ["regular", "silver", "golden"]
	for index: int in tiers.size():
		tier = index
		board = Color(["#B5511A", "#6689B7", "#A32B19"][tier])
		trim = Color(["#596581", "#B8D7F2", "#F8A11B"][tier])
		accent = Color(["#F9B131", "#E5FDFF", "#FFD146"][tier])
		jewel = Color(["#17CDD4", "#1685F5", "#FF234C"][tier])
		var chest := Node3D.new()
		chest.name = "Chest"
		var parts: Array[GeometryInstance3D] = [_body(), _lid(), _key(), _coins()]
		var names := ["Base", "Lid", "Key", "Coins"]
		for i: int in parts.size():
			parts[i].name = names[i]
			chest.add_child(parts[i])
			parts[i].owner = chest
			parts[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var scene := PackedScene.new()
		var result := scene.pack(chest)
		chest.free()
		var path := "res://motion/meshes/%s.scn" % tiers[index]
		if result != OK or ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Cannot bake " + path)
			quit(1)
			return
	quit()


func begin() -> void:
	mesh_builder = SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)


func bake() -> MeshInstance3D:
	mesh_builder.index()
	var part := MeshInstance3D.new()
	part.mesh = mesh_builder.commit()
	return part


func vert(p: Vector3, n: Vector3, col: Color, kind: float) -> void:
	mesh_builder.set_color(Color(col, kind))
	mesh_builder.set_normal(n)
	mesh_builder.add_vertex(p)


func quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, kind: float
) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		vert(p, n, col, kind)


func box(
	origin: Vector3,
	size: Vector3,
	color: Color,
	bevel: float = 0.025,
	mat: float = 0.3,
	basis3: Basis = Basis.IDENTITY
) -> void:
	var e := size * 0.5
	var b := minf(bevel, minf(e.x, minf(e.y, e.z)) * 0.88)
	var h := e - Vector3.ONE * b
	for dir: Vector3 in [D, -D, U, -U, Z, -Z]:
		var u: Vector3 = U if absf(dir.x) > 0.1 else D
		var v := dir.cross(u)
		var xx: float = u.abs().dot(e)
		var yy: float = v.abs().dot(e)
		var sx := [-xx, -xx + b, xx - b, xx]
		var sy := [-yy, -yy + b, yy - b, yy]
		var pts: Array[Vector3] = []
		var ns: Array[Vector3] = []
		for yi: int in 4:
			for xi: int in 4:
				var p: Vector3 = e * dir + u * sx[xi] + v * sy[yi]
				var near := p.clamp(-h, h)
				var normal: Vector3 = (p - near).normalized()
				pts.append(origin + basis3 * (near + normal * b))
				ns.append(basis3 * normal)
		for j: int in 3:
			for i: int in 3:
				var k := i + j * 4
				for l: int in [k, k + 1, k + 5, k, k + 5, k + 4]:
					vert(pts[l], ns[l], color, mat)


func disc(
	at: Vector3, r: float, h: float, dir: Vector3, col: Color, kind: float = 0.30, sides: int = 16
) -> void:
	var a: Vector3 = dir.cross(U if absf(dir.y) < .8 else D).normalized()
	var b: Vector3 = dir.cross(a)
	var top := at + dir * h * .5
	var lo := at - dir * h * .5
	for i: int in sides:
		var t := TAU * i / sides
		var v: Vector3 = a * cos(t) + b * sin(t)
		var w: Vector3 = a * cos(t + TAU / sides) + b * sin(t + TAU / sides)
		quad(
			lo + v * r,
			lo + w * r,
			top + w * r * .92,
			top + v * r * .92,
			(v + w + dir * .42).normalized(),
			col,
			kind
		)
		for p: Vector3 in [top, top + v * r * .92, top + w * r * .92]:
			vert(p, dir, col, kind)
		for p: Vector3 in [lo, lo + w * r, lo + v * r]:
			vert(p, -dir, col, kind)


func gem(o: Vector3, r: float, c: Color) -> void:
	var raised := o + Z * r * .52
	for i: int in 4:
		var t := TAU * i / 4
		var a := o + r * (D * cos(t) + U * sin(t))
		var b := o + r * (D * cos(t + PI / 2) + U * sin(t + PI / 2))
		var normal: Vector3 = (a - raised).cross(b - raised).normalized()
		for p: Vector3 in [raised, a, b]:
			vert(p, normal, c, .55)


func arch(x: float, width: float, radius: float, col: Color, kind: float) -> void:
	for i: int in 14:
		var angle: float = (float(i) + .5) * PI / 14.0
		var dir := Vector3(0, sin(angle), cos(angle))
		var mid := Vector3(x, .185, 1.0) + dir * radius
		box(
			mid,
			Vector3(width, 2.0 * radius * tan(PI / 28.0) + .004, .095),
			col,
			.018,
			kind,
			Basis(D, -angle)
		)


func _body() -> MeshInstance3D:
	begin()
	box(Vector3(0, -.405, 0), Vector3(3.2, 1.05, 1.92), ink, .095, .96)
	for i: int in 3:
		box(
			Vector3(0, -.785 + .36 * i, 0),
			Vector3(3.24, .354, 1.98),
			board.lightened(i * .043),
			.038,
			.02
		)
	for y: float in [-.95, .008]:
		box(Vector3(0, y, 0), Vector3(3.41, .2, 2.13), trim, .05)
	for i: float in [-1., 1.]:
		for z: float in [-1., 1.]:
			box(Vector3(1.5 * i, -.445, z * .913), Vector3(.34, 1.15, .34), trim, .042)
			for y: float in [-.92, -.425, .007]:
				disc(Vector3(i * 1.50, y, z * 1.1), .065, .07, Z * z, accent)
				disc(Vector3(i * 1.69, y, z * .91), .067, .06, D * i, accent)
		for x: float in [-1., 1.]:
			box(Vector3(x * .92, -.48, i * 1.005), Vector3(.265, 1.02, .105), trim, .029)
			for y: float in [-.72, -.25]:
				disc(Vector3(x * .92, y, i * 1.07), .054, .05, Z * i, accent)
		box(Vector3(0, .15, i * 1.002), Vector3(3.4, .09, .16), accent, .02)
		box(Vector3(1.604 * i, .15, 0), Vector3(.16, .09, 2.05), accent, .02)
		box(Vector3(1.626 * i, -.37, 0), Vector3(.09, .49, .8), trim, .03)
		for l: int in 10:
			var a := l * TAU / 10
			box(
				Vector3(i * 1.723, -.495 + sin(a) * .251, .25 * cos(a)),
				Vector3(.093, .196, .082),
				accent,
				.024,
				.30,
				Basis(D, -a)
			)
	box(Vector3(0, .119, 0), Vector3(3.05, .075, 1.86), Color("#653014"), .024, .76)
	box(Vector3(0, -.163, 1.12), Vector3(.70, .71, .13), ink, .095, .96, Basis(Z, PI / 4))
	box(Vector3(0, -.163, 1.145), Vector3(.644, .644, .14), accent, .07, .30, Basis(Z, PI / 4))
	disc(Vector3(0, -.139, 1.214), .284, .08, Z, trim, .3, 12)
	disc(Vector3(0, -.08, 1.27), .106, .02, Z, ink, .96)
	box(Vector3(0, -.22, 1.27), Vector3(.122, .221, .024), ink, .01, .96)
	return bake()


func _lid() -> MeshInstance3D:
	begin()
	for i: int in 13:
		var a: float = (float(i) + .5) * PI / 13.0
		var dir := Vector3(0, sin(a), cos(a))
		box(
			Vector3(0, .185, 1) + dir * .952,
			Vector3(3.205, .245, .097),
			board.lightened(.025 * (i % 3)),
			.021,
			.02,
			Basis(D, -a)
		)
	for side: float in [-1., 1.]:
		for i: int in 18:
			var q: float = i * PI / 18.0
			var a := side * 1.597 * D + Vector3(0, .185, 1.0)
			for p: Vector3 in [
				a,
				a + Vector3(0, sin(q), cos(q)) * .98,
				a + Vector3(0, sin(q + PI / 18), cos(q + PI / 18)) * .98
			]:
				vert(p, D * side, board.darkened(.16), .02)
		for f: float in [.92, 1.515]:
			arch(side * f, .25 if f < 1.0 else .307, 1.018, trim, .30)
			for a: float in [.29, 1.14, 2.00, 2.85]:
				var n := Vector3(0, sin(a), cos(a))
				disc(Vector3(side * f, .185, 1) + n * 1.073, .063, .071, n, accent)
		box(Vector3(0, .213, 1.0 + side * .988), Vector3(3.42, .155, .187), trim, .041)
		box(Vector3(1.604 * side, .211, 1.), Vector3(.173, .15, 2.06), trim, .036)
	box(Vector3(0, .493, 1.982), Vector3(.51, .51, .174), accent, .048, .3, Basis(Z, PI / 4.0))
	gem(Vector3(0, .497, 2.077), .256, jewel)
	if tier == 2:
		for i: float in [-1., 1.]:
			box(
				Vector3(i * .415, .49, 2.02),
				Vector3(.35, .069, .096),
				accent,
				.016,
				.3,
				Basis(Z, i * .32)
			)
			box(
				Vector3(i * .437, .388, 2.03),
				Vector3(.243, .052, .09),
				accent,
				.015,
				.3,
				Basis(Z, i * .24)
			)
	var lid := bake()
	lid.position = Vector3(0, 0, -1.)
	return lid


func _key() -> MeshInstance3D:
	begin()
	disc(Vector3(0, 0, .26), .072, .60, Z, Color("#FFB829"))
	disc(Vector3(0, 0, .44), .111, .083, Z, Color("#FFDA56"))
	for i: int in 3:
		var angle := TAU * i / 3.0 + PI / 2.0
		var off := Vector3(cos(angle) * .127, sin(angle) * .127, .613)
		for j: int in 12:
			var a := j * TAU / 12
			box(
				off + Vector3(.128 * cos(a), .128 * sin(a), 0),
				Vector3(.066, .09, .074),
				Color("#FFD35A"),
				.018,
				.3,
				Basis(Z, a)
			)
	gem(Vector3(0, 0, .66), .11, jewel)
	var key := bake()
	key.position = Vector3(0, -.09, 1.287)
	return key


func _coins() -> MultiMeshInstance3D:
	begin()
	disc(Vector3.ZERO, .166, .043, U, Color("#ec8720"), .30, 16)
	disc(.025 * U, .145, .013, U, Color("#ffce36"), .30, 16)
	disc(.029 * U, .11, .015, U, Color("#f8a21a"), .30, 16)
	box(Vector3(0, .038, 0), Vector3(.106, .021, .106), Color("#ffe371"), .007, .3, Basis(U, .785))
	mesh_builder.index()
	var coins := MultiMesh.new()
	coins.mesh = mesh_builder.commit()
	coins.transform_format = MultiMesh.TRANSFORM_3D
	coins.instance_count = 45
	var rng := RandomNumberGenerator.new()
	rng.seed = 3394
	for j: int in 5:
		for i: int in 9:
			var x: float = (i - 4) * .322 + rng.randf_range(-.035, .035)
			var z: float = (j - 2) * .334 + rng.randf_range(-.025, .025)
			var at := Vector3(
				x,
				(
					.231
					+ .317 * (1. - absf(x) / 1.45) * (1. - absf(z) / .9)
					+ rng.randf_range(-.045, .055)
				),
				z
			)
			var tilt := Vector3(
				rng.randf_range(-.31, .31), rng.randf() * 3, rng.randf_range(-.4, .4)
			)
			coins.set_instance_transform(j * 9 + i, Transform3D(Basis.from_euler(tilt), at))
	var pile := MultiMeshInstance3D.new()
	pile.multimesh = coins
	return pile
