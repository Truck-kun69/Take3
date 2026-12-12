extends SceneTree
## Launcher for the balance harness: loads a Node script once the autoloads exist.
##   godot --headless --path godot -s res://tests/bal_launch.gd -- res://tests/bal_sim.gd <mode> <args...>
## (see tools/balance/run_matrix.sh)
var n := 0
func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		var a := OS.get_cmdline_user_args()
		var s: GDScript = load(a[0])
		var node: Node = s.new()
		root.add_child(node)
	return false
