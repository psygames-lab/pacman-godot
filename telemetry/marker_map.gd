extends RefCounted

const Defaults = preload("res://telemetry/marker_config.json")
const Hed = preload("res://analysis/hed/mapping.json")
const Sidecar = preload("res://analysis/hed/events.json")

# Preserve the actual marker assignments and HED columns for custom sessions.
static func snapshot(dir: String, config: Dictionary) -> bool:
	if config.catalog_version == Defaults.data.catalog_version:
		return true
	var mapping: Dictionary = Hed.data.duplicate(true)
	mapping.catalog_version = config.catalog_version
	mapping.mapping_version = config.catalog_version
	for rule in config.rules:
		for entry in mapping.rules:
			if entry.get("columns", {}).get("event_kind") == rule.id:
				entry.columns.marker_code = rule.code
	var files := {"marker_config.json": config, "mapping.json": mapping, "events.json": Sidecar.data}
	for name in files:
		var file := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
		if not file:
			return false
		file.store_string(JSON.stringify(files[name], "  ") + "\n")
		file.flush()
		if file.get_error() != OK:
			return false
	return true
