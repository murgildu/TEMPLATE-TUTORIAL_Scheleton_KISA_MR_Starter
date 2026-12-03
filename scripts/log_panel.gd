extends Node3D
## Shows the most recent log entries on a panel in the room.
##
## The upper part rolls: new entries push old ones out. The lower part is
## pinned: it keeps the newest entry of each tag in [member pinned_tags], so a
## status such as "Room loaded" stays readable however much happens after it.

## Number of rolling entries shown.
@export var max_lines: int = 12

## Longer rolling entries are cut to this many characters.
@export var max_characters: int = 88

## Entries below this level are left out. Set it to Debug to also see every
## button, gesture and tracking change.
@export_enum("Debug", "Info", "Warn", "Error") var lowest_level: int = 1

## The newest entry with each of these tags is kept at the bottom of the
## panel, in full. The tag is the first argument of Log.info() and friends.
@export var pinned_tags: PackedStringArray = PackedStringArray(["room"])

@onready var _text: Label3D = $Text
@onready var _pinned: Label3D = $Pinned


func _ready() -> void:
	Log.entry_added.connect(_on_entry_added)
	_refresh()


func _on_entry_added(_line: String, level: int) -> void:
	if level >= lowest_level:
		_refresh()


func _refresh() -> void:
	var lines := PackedStringArray()
	for line in Log.recent(max_lines, lowest_level):
		lines.append(line.left(max_characters))
	_text.text = "\n".join(lines)

	var pinned := PackedStringArray()
	for tag in pinned_tags:
		var line := Log.latest(tag)
		if not line.is_empty():
			pinned.append(line)
	_pinned.text = "\n".join(pinned)
