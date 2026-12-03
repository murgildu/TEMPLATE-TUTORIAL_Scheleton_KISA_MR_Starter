extends Node
## Shows or hides every node of one group, including nodes that join later.
##
## Room pieces are created at run time by the Scene Manager, so there is no
## single node to hide. Their scenes put the visible part in a group instead,
## and this node switches the whole group. Hiding never touches collisions.

## Emitted after the group was switched.
signal visibility_changed(shown: bool)

## The group to switch.
@export var group: StringName

## Whether the group is visible. Also the state new members start in.
@export var shown: bool = true: set = set_shown


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_apply()


## Show or hide the whole group.
func set_shown(value: bool) -> void:
	shown = value
	if is_inside_tree():
		_apply()
		Log.info("view", "%s is %s" % [name, "shown" if shown else "hidden"])
		visibility_changed.emit(shown)


## Flip between shown and hidden.
func toggle() -> void:
	set_shown(not shown)


func _apply() -> void:
	get_tree().call_group(group, &"set_visible", shown)


func _on_node_added(node: Node) -> void:
	if node.is_in_group(group):
		node.set(&"visible", shown)
