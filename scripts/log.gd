extends Node
## Application log, available everywhere as the autoload [code]Log[/code].
##
## Use it instead of print():
## [codeblock]
## Log.info("anchors", "Anchor saved", {"uuid": uuid})
## Log.warn("room", "No scene data on this headset")
## [/codeblock]
##
## Every entry is written to the Godot output, so it reaches three places:
## [br]- the editor Output panel, and [code]adb logcat[/code] on a headset;
## [br]- the rotating log files in [code]user://logs/[/code]. Those are written
## by the engine (Project Settings > Debug > File Logging) and also contain
## engine and script errors. [code]tools/pull_logs.sh[/code] copies them from a
## headset;
## [br]- anything connected to [signal entry_added], such as the log panel
## shown in the room.

## Emitted after an entry has been written.
signal entry_added(line: String, level: Level)

enum Level { DEBUG, INFO, WARN, ERROR }

const LEVEL_NAMES: PackedStringArray = ["DEBUG", "INFO", "WARN", "ERROR"]

## Entries below this level are dropped.
var minimum_level: Level = Level.DEBUG

## How many entries [method recent] can return.
var history_size: int = 500

var _history: PackedStringArray = []
var _history_levels: PackedInt32Array = []
var _latest_by_tag: Dictionary[String, String] = {}


func _ready() -> void:
	info("app", "%s %s started" % [
		ProjectSettings.get_setting("application/config/name"),
		ProjectSettings.get_setting("application/config/version", "")], {
		"godot": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"device": OS.get_model_name(),
		"debug_build": OS.is_debug_build(),
		"date": Time.get_date_string_from_system(),
	})


## Detail that only matters while investigating a problem.
func debug(tag: String, message: String, data: Dictionary = {}) -> void:
	_add(Level.DEBUG, tag, message, data)


## Something that happened and is worth knowing about.
func info(tag: String, message: String, data: Dictionary = {}) -> void:
	_add(Level.INFO, tag, message, data)


## Something unexpected that the app can carry on from.
func warn(tag: String, message: String, data: Dictionary = {}) -> void:
	_add(Level.WARN, tag, message, data)


## Something failed.
func error(tag: String, message: String, data: Dictionary = {}) -> void:
	_add(Level.ERROR, tag, message, data)


## The most recent entries at or above [param lowest_level], oldest first.
func recent(count: int = 20, lowest_level: int = Level.DEBUG) -> PackedStringArray:
	var found := PackedStringArray()
	var index := _history.size() - 1
	while index >= 0 and found.size() < count:
		if _history_levels[index] >= lowest_level:
			found.append(_history[index])
		index -= 1
	found.reverse()
	return found


## The newest entry written with [param tag] at Info level or above, or an
## empty string. Unlike [method recent] it never drops out of the history, so
## it suits a status that must stay readable, such as the state of the room.
func latest(tag: String) -> String:
	return _latest_by_tag.get(tag, "")


func _add(level: Level, tag: String, message: String, data: Dictionary) -> void:
	if level < minimum_level:
		return

	var line := "%s %-5s [%s] %s" % [_clock(), LEVEL_NAMES[level], tag, message]
	if not data.is_empty():
		line += " " + JSON.stringify(data)

	# Warnings and errors go through the engine's own channels so they are
	# marked as such in the editor debugger, in logcat and in the log file.
	match level:
		Level.ERROR:
			push_error(line)
		Level.WARN:
			push_warning(line)
		_:
			print(line)

	_history.append(line)
	_history_levels.append(level)
	if level >= Level.INFO:
		_latest_by_tag[tag] = line
	if _history.size() > history_size:
		_history = _history.slice(_history.size() - history_size)
		_history_levels = _history_levels.slice(_history_levels.size() - history_size)

	entry_added.emit(line, level)


# Local wall-clock time with milliseconds, e.g. 14:02:11.120
func _clock() -> String:
	var now := Time.get_time_dict_from_system()
	var milliseconds := int(fmod(Time.get_unix_time_from_system(), 1.0) * 1000.0)
	return "%02d:%02d:%02d.%03d" % [now.hour, now.minute, now.second, milliseconds]
