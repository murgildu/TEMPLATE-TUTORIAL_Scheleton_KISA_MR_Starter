extends Node3D
## Shows the most recent log entries on a panel in the room.

## Number of entries shown.
@export var max_lines: int = 12

## Longer entries are cut to this many characters.
@export var max_characters: int = 66

## Entries below this level are left out. Set it to Debug to also see every
## button, gesture and tracking change.
@export_enum("Debug", "Info", "Warn", "Error") var lowest_level: int = 1

@onready var _text: Label3D = $Text


func _ready() -> void:
	Log.entry_added.connect(_on_entry_added)
	_refresh()


func _on_entry_added(_line: String, _level: int) -> void:
	_refresh()


func _refresh() -> void:
	var lines := PackedStringArray()
	for line in Log.recent(max_lines, lowest_level):
		lines.append(line.left(max_characters))
	_text.text = "\n".join(lines)
