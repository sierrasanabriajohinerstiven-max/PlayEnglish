class_name Log
extends RefCounted
## Registro centralizado. Escribe en consola y en user://logs/game.log.
## Los errores nunca son silenciosos: siempre pasan por push_error().

const LOG_DIR := "user://logs"
const LOG_FILE := "user://logs/game.log"
const MAX_BYTES := 512 * 1024

static var error_count := 0
static var warn_count := 0
static var _file: FileAccess = null
static var _open_attempted := false


static func info(msg: String, ctx: String = "") -> void:
	_write("INFO", msg, ctx)


static func warn(msg: String, ctx: String = "") -> void:
	warn_count += 1
	_write("WARN", msg, ctx)
	push_warning(_format(msg, ctx))


static func error(msg: String, ctx: String = "") -> void:
	error_count += 1
	_write("ERROR", msg, ctx)
	push_error(_format(msg, ctx))


static func _format(msg: String, ctx: String) -> String:
	return "[%s] %s" % [ctx, msg] if ctx != "" else msg


static func _write(level: String, msg: String, ctx: String) -> void:
	var line := "%s [%s] %s" % [Time.get_datetime_string_from_system(), level, _format(msg, ctx)]
	print(line)
	_ensure_open()
	if _file != null:
		_file.store_line(line)
		if level != "INFO":
			_file.flush()


static func _ensure_open() -> void:
	if _open_attempted:
		return
	_open_attempted = true
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	if FileAccess.file_exists(LOG_FILE):
		var size := FileAccess.get_file_as_bytes(LOG_FILE).size()
		if size > MAX_BYTES:
			DirAccess.rename_absolute(LOG_FILE, LOG_DIR + "/game.old.log")
	_file = FileAccess.open(LOG_FILE, FileAccess.READ_WRITE)
	if _file == null:
		_file = FileAccess.open(LOG_FILE, FileAccess.WRITE)
	if _file != null:
		_file.seek_end()
	else:
		push_warning("Log: no se pudo abrir %s (error %d)" % [LOG_FILE, FileAccess.get_open_error()])
