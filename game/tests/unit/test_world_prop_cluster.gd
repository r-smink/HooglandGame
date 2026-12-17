extends GutTest


func test_fills_multimesh_when_entering_the_tree() -> void:
	var cluster := PropCluster.new()
	cluster.prop_mesh = BoxMesh.new()
	cluster.add_copy(Transform3D(Basis(Vector3.UP, 0.5), Vector3(1, 2, 3)))
	cluster.add_copy(Transform3D(Basis.IDENTITY, Vector3(4, 5, 6)))
	add_child_autofree(cluster)
	assert_eq(cluster.multimesh.instance_count, 2)
	assert_eq(cluster.transforms[3], 1.0)
	assert_eq(cluster.transforms[19], 5.0)
