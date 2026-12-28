extends Node
# Hitting trees and rocks: which sound a punch, a wrong tool and the right tool make, here and on a client.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client. Not part of the game.
const AXE := preload("res://src/resources/item_definitions/starter_axe.tres")
const PICKAXE := preload("res://src/resources/item_definitions/starter_pickaxe.tres")
const HANDS := preload("res://src/resources/item_definitions/unarmed.tres")
const SOUNDS := {
	"punch": preload("res://src/resources/sounds/tree_punch.tres"), "dull": preload("res://src/resources/sounds/tree_dull.tres"),
	"chop": preload("res://src/resources/sounds/tree_chop.tres"), "leaves": preload("res://src/resources/sounds/tree_leaves.tres"),
	"rock_dull": preload("res://src/resources/sounds/rock_dull.tres"), "rock_mine": preload("res://src/resources/sounds/rock_mine.tres"),
}
var role := OS.get_environment("T_ROLE")
var answer = null
var heard := []
func _ready() -> void:
	if role == "": return
	get_tree().node_added.connect(_on_node_added)
	await get_tree().create_timer(1.0).timeout
	match role:
		"sp": sp()
		"host": host()
		_: client()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func registry() -> HarvestRegistryComponent: return HarvestRegistryComponent.find_in(get_tree().root)
func _on_node_added(n: Node) -> void:
	if n is OneShotSound:
		for key in SOUNDS: if SOUNDS[key].stream == n.stream: heard.append(key)
# The ids of a standing tree and a rock that exist as nodes here, one with room for a few hits.
func find_id(rock: bool) -> Vector3i:
	for n in get_tree().root.find_children("*", "HarvestableComponent", true, false):
		if RockFieldComponent.is_rock_id(n.id) == rock and registry()._get_node_for(n.id): return n.id
	return Vector3i(-1, -1, -1)
func hit(id: Vector3i, tool: ToolData, hitter := 1) -> void:
	var at: Vector3 = registry()._get_base(id)
	registry().apply_hit(id, tool, hitter, at + Vector3.RIGHT, at + Vector3.UP, null)
func sp() -> void:
	await w(5.0)
	var tree := find_id(false); var rock := find_id(true)
	ok("found a tree %s" % tree, tree.x >= 0)
	for c in [[HANDS, "punch"], [PICKAXE.tool_data, "dull"], [AXE.tool_data, "chop"]]:
		heard.clear(); registry().show_hit(tree, registry()._get_base(tree) + Vector3.UP, registry().get_data(tree).get_hit_kind(c[0]))
		ok("tree: %s, with leaves %s" % [c[1], heard], heard == [c[1], "leaves"])
	if rock.x < 0: say("no rock near the spawn, rock sounds not checked")
	else:
		for c in [[HANDS, "rock_dull"], [AXE.tool_data, "rock_dull"], [PICKAXE.tool_data, "rock_mine"]]:
			heard.clear(); registry().show_hit(rock, registry()._get_base(rock) + Vector3.UP, registry().get_data(rock).get_hit_kind(c[0]))
			ok("rock: %s %s" % [c[1], heard], heard == [c[1]])
	get_tree().quit()
func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while multiplayer.get_peers().is_empty(): await w(0.2)
	var c: int = multiplayer.get_peers()[0]
	for i in 100:
		if c in NetworkHandler.world_peers: break
		await w(0.2)
	await w(5.0)
	var tree := find_id(false)
	for t in [[HANDS, "punch"], [PICKAXE.tool_data, "dull"], [AXE.tool_data, "chop"]]:
		await ask(c, "clear"); heard.clear(); hit(tree, t[0]); await w(0.5)
		var theirs = await ask(c, "heard")
		ok("the host hits a tree, the client hears %s %s" % [t[1], theirs], theirs == [t[1], "leaves"])
	heard.clear(); await ask(c, "clear"); hit(tree, PICKAXE.tool_data, c); await w(0.5)
	var own = await ask(c, "heard")
	ok("a client's hit: the host hears dull %s, the client isn't told again %s" % [heard, own], heard == ["dull", "leaves"] and own == [])
	await w(0.5); get_tree().quit()
func client() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
	multiplayer.server_disconnected.connect(func(): get_tree().quit())
func ask(id: int, what: String):
	answer = null; _ask.rpc_id(id, what)
	for i in 100:
		if answer != null: return answer
		await w(0.05)
	return answer
@rpc("any_peer") func _ask(what: String):
	if what == "clear": heard.clear()
	_reply.rpc_id(1, heard)
@rpc("any_peer") func _reply(value): answer = value
