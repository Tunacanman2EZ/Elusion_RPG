# scenetext.gd - a scene file (.tscn) changed as text, for Move things
# (movetool.gd): a thing's spot set, a thing copied, a prop scene added, a
# thing taken away - and nothing else in the file touched, so the diff the
# owner commits is those changes alone.
#
# The file is read as SECTIONS: each starts at a header line ([gd_scene],
# [ext_resource], [sub_resource], [node], [connection], [editable]) and runs
# to the next. Written back by joining them, so an untouched file comes back
# byte for byte, line ends and all. A NODE is named by its PATH from the
# scene's root, as Godot writes parents: "." for the root itself, "props" for
# a child of the root, "ysortworld/props/bush" further down.
#
#   set_position(path, at)      its `position =` line, rewritten or added
#                               where Godot would put it (BEFORE_POSITION)
#   copy(path, new_name, at)    the node and everything under it, again,
#                               beside it: its [editable] lines and the
#                               connections that reach into it too, new
#                               unique_ids, the copy at `at`
#   add_instance(parent, name, scene, uid, at)
#                               a prop scene placed: its [ext_resource]
#                               found or added, the node as the parent's
#                               last child
#   remove(path)                the node and everything under it gone, and
#                               any resource only they used
extends RefCounted


const HEADS := ["gd_scene", "gd_resource", "ext_resource", "sub_resource", "node",
	"connection", "editable", "resource"]
# The properties Godot writes before a Node2D's position (Node's and
# CanvasItem's), so a position added where there was none goes where Godot
# itself would write it, and its next save of the scene moves nothing.
const BEFORE_POSITION := ["process_mode", "process_priority",
	"process_physics_priority", "process_thread_group", "physics_interpolation_mode",
	"auto_translate_mode", "editor_description", "unique_name_in_owner", "visible",
	"modulate", "self_modulate", "show_behind_parent", "top_level", "clip_children",
	"light_mask", "visibility_layer", "z_index", "z_as_relative", "y_sort_enabled",
	"texture_filter", "texture_repeat", "material", "use_parent_material"]

var eol: String = "\n"
# {"kind": the header's word, "lines": PackedStringArray, header first}.
var sections: Array = []
# Anything before the first header (nothing, in a file Godot wrote).
var lead: PackedStringArray = PackedStringArray()


func read(source: String) -> void:
	eol = "\r\n" if source.contains("\r\n") else "\n"
	sections = []
	lead = PackedStringArray()
	# Each section's lines gathered here, and kept when the next header comes.
	var kind_now: String = ""
	var gathered := PackedStringArray()
	for line in source.split(eol):
		var kind: String = kind_of(line)
		if kind == "":
			gathered.append(line)
			continue
		if kind_now == "":
			lead = gathered
		else:
			sections.append({"kind": kind_now, "lines": gathered})
		kind_now = kind
		gathered = PackedStringArray([line])
	if kind_now == "":
		lead = gathered
	else:
		sections.append({"kind": kind_now, "lines": gathered})


func text() -> String:
	var all: PackedStringArray = lead.duplicate()
	for section in sections:
		all.append_array(section["lines"])
	return eol.join(all)


# =============================================================================
# READING HEADERS
# =============================================================================

static func kind_of(line: String) -> String:
	"""The header's word ("node", "ext_resource"...), or "" for any other line."""
	if not line.begins_with("["):
		return ""
	var close: int = line.find("]")
	var space: int = line.find(" ")
	var end: int = space if space > 0 and (close < 0 or space < close) else close
	if end < 2:
		return ""
	var word: String = line.substr(1, end - 1)
	return word if HEADS.has(word) else ""


static func attr(line: String, key: String) -> String:
	"""A header's key="value", or ""."""
	var at: int = line.find(" " + key + "=\"")
	if at < 0:
		return ""
	at += key.length() + 3
	var end: int = line.find("\"", at)
	return line.substr(at, end - at) if end >= at else ""


static func path_of(line: String) -> String:
	"""A [node] header's path from the root: "." for the root."""
	if not line.contains(" parent=\""):
		return "."
	var parent: String = attr(line, "parent")
	var called: String = attr(line, "name")
	return called if parent == "." else parent + "/" + called


static func inside(path: String, top: String) -> bool:
	return path == top or path.begins_with(top + "/")


func find_node(path: String) -> int:
	for i in sections.size():
		if sections[i]["kind"] == "node" and path_of(sections[i]["lines"][0]) == path:
			return i
	return -1


func names_under(parent_path: String) -> Array:
	"""The names of the file's children of `parent_path`."""
	var found: Array = []
	for section in sections:
		if section["kind"] != "node":
			continue
		var head: String = section["lines"][0]
		if head.contains(" parent=\"") and attr(head, "parent") == parent_path:
			found.append(attr(head, "name"))
	return found


func _subtree(path: String) -> Array:
	"""Indexes of the [node] sections of `path` and everything under it."""
	var found: Array = []
	for i in sections.size():
		if sections[i]["kind"] == "node" and inside(path_of(sections[i]["lines"][0]), path):
			found.append(i)
	return found


func _last_of(kind: String) -> int:
	var last: int = -1
	for i in sections.size():
		if sections[i]["kind"] == kind:
			last = i
	return last


# =============================================================================
# A THING'S SPOT
# =============================================================================

func set_position(path: String, at: Vector2) -> bool:
	var i: int = find_node(path)
	if i < 0:
		return false
	var lines: PackedStringArray = sections[i]["lines"]
	var said: String = "position = " + vector_text(at)
	var insert_at: int = 1
	for j in range(1, lines.size()):
		if lines[j] == "":
			break
		var key: String = lines[j].get_slice(" = ", 0)
		if key == "position":
			lines[j] = said
			sections[i]["lines"] = lines
			return true
		if insert_at == j and BEFORE_POSITION.has(key):
			insert_at = j + 1
	lines.insert(insert_at, said)
	sections[i]["lines"] = lines
	return true


static func vector_text(v: Vector2) -> String:
	"""As Godot writes it: Vector2(1680, 512), Vector2(10.5, -3)."""
	return "Vector2(%s, %s)" % [number_text(v.x), number_text(v.y)]


static func number_text(n: float) -> String:
	if is_equal_approx(n, roundf(n)):
		return str(int(roundf(n)))
	return str(n)


# =============================================================================
# A COPY
# =============================================================================

func copy(path: String, new_name: String, at: Vector2) -> String:
	"""`path` and all under it again, as `new_name` beside it, at `at`.
	Returns the copy's path, or "" when `path` is not in the file."""
	var nodes: Array = _subtree(path)
	if nodes.is_empty() or path == ".":
		return ""
	var head: String = sections[nodes[0]]["lines"][0]
	var parent: String = attr(head, "parent")
	var new_path: String = new_name if parent == "." else parent + "/" + new_name
	var used: Dictionary = _unique_ids()
	var clones: Array = []
	for i in nodes:
		var lines: PackedStringArray = (sections[i]["lines"] as PackedStringArray).duplicate()
		var line: String = lines[0]
		if i == nodes[0]:
			line = line.replace(" name=\"%s\"" % attr(line, "name"), " name=\"%s\"" % new_name)
		else:
			var under: String = attr(line, "parent")
			line = line.replace(" parent=\"%s\"" % under, " parent=\"%s\"" % (new_path + under.substr(path.length())))
		lines[0] = _new_unique_id(line, used)
		if lines[-1] != "":
			lines.append("")
		clones.append({"kind": "node", "lines": lines})
	var at_index: int = nodes[-1] + 1
	_blank_end(nodes[-1])
	for k in clones.size():
		sections.insert(at_index + k, clones[k])
	# What reaches into it: its signals, and the [editable] children shown.
	var joins: Array = []
	var shown: Array = []
	for section in sections:
		var line: String = section["lines"][0]
		if section["kind"] == "connection":
			var from: String = attr(line, "from")
			var to: String = attr(line, "to")
			if inside(from, path) or inside(to, path):
				if inside(from, path):
					line = line.replace(" from=\"%s\"" % from, " from=\"%s\"" % (new_path + from.substr(path.length())))
				if inside(to, path):
					line = line.replace(" to=\"%s\"" % to, " to=\"%s\"" % (new_path + to.substr(path.length())))
				joins.append(line)
		elif section["kind"] == "editable":
			var open: String = attr(line, "path")
			if inside(open, path):
				shown.append(line.replace(" path=\"%s\"" % open, " path=\"%s\"" % (new_path + open.substr(path.length()))))
	for line in joins:
		_add_one_liner("connection", line)
	for line in shown:
		_add_one_liner("editable", line)
	set_position(new_path, at)
	return new_path


func _add_one_liner(kind: String, line: String) -> void:
	"""A one-line section ([connection], [editable], [ext_resource]) after the
	last of its kind, as Godot writes them - one under another, the blank
	line after the last. The first of a kind goes at the end of the file."""
	var last: int = _last_of(kind)
	if kind == "ext_resource" and last < 0:
		last = 0
	var lines := PackedStringArray([line])
	if last < 0:
		_blank_end(sections.size() - 1)
		lines.append("")
		sections.append({"kind": kind, "lines": lines})
		return
	# The blank line(s) after the last one move to the new last one.
	var before: PackedStringArray = sections[last]["lines"]
	while before.size() > 1 and before[-1] == "":
		before.remove_at(before.size() - 1)
		lines.append("")
	sections[last]["lines"] = before
	sections.insert(last + 1, {"kind": kind, "lines": lines})


func _blank_end(i: int) -> void:
	"""Section `i` ending with a blank line, so one after it stands apart."""
	var lines: PackedStringArray = sections[i]["lines"]
	if lines.is_empty() or lines[-1] != "":
		lines.append("")
	sections[i]["lines"] = lines


func _unique_ids() -> Dictionary:
	var used: Dictionary = {}
	for section in sections:
		if section["kind"] == "node":
			var line: String = section["lines"][0]
			var id: int = unique_id_of(line)
			if id > 0:
				used[id] = true
	return used


static func unique_id_of(line: String) -> int:
	"""A [node] header's unique_id, or 0. Read digit by digit: to_int() on the
	rest of the line would take the digits of its ExtResource id too."""
	var at: int = line.find(" unique_id=")
	if at < 0:
		return 0
	var end: int = at + 11
	while end < line.length() and line[end].is_valid_int():
		end += 1
	return line.substr(at + 11, end - at - 11).to_int()


static func _new_unique_id(line: String, used: Dictionary) -> String:
	"""`line` with a unique_id no other node has; one without keeps none."""
	var at: int = line.find(" unique_id=")
	if at < 0:
		return line
	var end: int = at + 11
	while end < line.length() and line[end].is_valid_int():
		end += 1
	var id: int = 0
	while id <= 0 or used.has(id):
		id = randi_range(1, 2147483646)
	used[id] = true
	return line.substr(0, at + 11) + str(id) + line.substr(end)


# =============================================================================
# A PROP SCENE PLACED
# =============================================================================

func add_instance(parent_path: String, new_name: String, scene_path: String, uid_text: String, at: Vector2) -> String:
	"""A new `scene_path` under `parent_path` (its last child), at `at`.
	Returns its path, or "" with no such parent in the file."""
	var family: Array = _subtree(parent_path)
	if family.is_empty():
		return ""
	var id: String = ""
	var ids: Dictionary = {}
	for section in sections:
		if section["kind"] != "ext_resource":
			continue
		var line: String = section["lines"][0]
		ids[attr(line, "id")] = true
		if attr(line, "path") == scene_path and attr(line, "type") == "PackedScene":
			id = attr(line, "id")
	if id == "":
		var n: int = 1
		while ids.has("move_%d" % n):
			n += 1
		id = "move_%d" % n
		var uid_part: String = " uid=\"%s\"" % uid_text if uid_text.begins_with("uid://") else ""
		_add_one_liner("ext_resource", "[ext_resource type=\"PackedScene\"%s path=\"%s\" id=\"%s\"]" % [uid_part, scene_path, id])
		family = _subtree(parent_path)
	var uses_ids: bool = not _unique_ids().is_empty()
	var head: String = "[node name=\"%s\" parent=\"%s\"" % [new_name, parent_path]
	if uses_ids:
		head = _new_unique_id(head + " unique_id=0", _unique_ids())
	head += " instance=ExtResource(\"%s\")]" % id
	_blank_end(family[-1])
	sections.insert(family[-1] + 1, {"kind": "node", "lines": PackedStringArray([head, "position = " + vector_text(at), ""])})
	var new_path: String = new_name if parent_path == "." else parent_path + "/" + new_name
	return new_path


# =============================================================================
# TAKEN AWAY
# =============================================================================

func remove(path: String) -> bool:
	"""`path` and everything under it gone, its connections and [editable]
	lines with it, and any resource only those used. False when it is not
	in the file."""
	if path == "." or find_node(path) < 0:
		return false
	var used_by_gone: Dictionary = {}
	var i: int = sections.size() - 1
	while i >= 0:
		var section: Dictionary = sections[i]
		var line: String = section["lines"][0]
		var goes: bool = false
		match str(section["kind"]):
			"node":
				goes = inside(path_of(line), path)
			"connection":
				goes = inside(attr(line, "from"), path) or inside(attr(line, "to"), path)
			"editable":
				goes = inside(attr(line, "path"), path)
		if goes:
			for ref in _references(section["lines"]):
				used_by_gone[ref] = true
			_drop(i)
		i -= 1
	# A resource nothing uses now goes too - and what only it used, in turn.
	var again: bool = true
	while again:
		again = false
		for ref in used_by_gone.keys():
			var at: int = _resource_index(ref)
			if at < 0 or _still_used(ref, at):
				continue
			for inner in _references(sections[at]["lines"]):
				used_by_gone[inner] = true
			_drop(at)
			used_by_gone.erase(ref)
			again = true
			break
	return true


func _drop(i: int) -> void:
	"""Section `i` out, its blank lines kept by the section before it when that
	one has none (so the sections either side stay apart)."""
	var lines: PackedStringArray = sections[i]["lines"]
	if i > 0 and lines.size() > 1 and lines[-1] == "":
		var before: PackedStringArray = sections[i - 1]["lines"]
		if before[-1] != "":
			while lines.size() > 1 and lines[-1] == "":
				before.append("")
				lines.remove_at(lines.size() - 1)
			sections[i - 1]["lines"] = before
	sections.remove_at(i)


static func _references(lines: PackedStringArray) -> Array:
	"""Each ExtResource("id") and SubResource("id") in `lines`, as "ext:id" and
	"sub:id"."""
	var found: Array = []
	for line in lines:
		for kind in [["ExtResource(\"", "ext:"], ["SubResource(\"", "sub:"]]:
			var at: int = line.find(kind[0])
			while at >= 0:
				var start: int = at + str(kind[0]).length()
				var end: int = line.find("\"", start)
				if end < 0:
					break
				found.append(str(kind[1]) + line.substr(start, end - start))
				at = line.find(kind[0], end)
	return found


func _resource_index(ref: String) -> int:
	var kind: String = "ext_resource" if ref.begins_with("ext:") else "sub_resource"
	var id: String = ref.substr(4)
	for i in sections.size():
		if sections[i]["kind"] == kind and attr(sections[i]["lines"][0], "id") == id:
			return i
	return -1


func _still_used(ref: String, own: int) -> bool:
	for i in sections.size():
		if i != own and _references(sections[i]["lines"]).has(ref):
			return true
	return false
