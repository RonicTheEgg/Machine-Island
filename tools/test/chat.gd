# Names, player list, name tags, chat, popups, commands, kick and ban.
# Test autoload, copied to res://_test/suite.gd in the scratch copy by tools/test/run.py.
# Roles (env T_ROLE): sp, host, client, late, shost (screenshots). Not part of the game.
extends Node
var role := OS.get_environment("T_ROLE")
var out_dir := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
var heard: Array[String] = []
var answers := {}
func _ready() -> void:
	if role == "": return
	# Before anything is sent. Every process shares one settings file, so nothing is saved.
	Settings.player.player_name = {"host": "Sam", "shost": "Sam", "client": "sam", "late": "Bob  Lee\n"}.get(role, "Solo")
	Settings.player.color_index = 2
	Settings.player.install_id = "install_" + role
	await get_tree().create_timer(1.0).timeout
	chat().notice_received.connect(func(t): heard.append(t))
	chat().message_received.connect(func(s, t): heard.append("%s: %s" % [s.player_name, t]))
	match role:
		"sp": sp()
		"host": host()
		"shost": shost()
		_: client()
func say(s) -> void: print("[%s] %5.1f %s" % [role, Time.get_ticks_msec() / 1000.0, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func root() -> Node: return get_tree().current_scene.get_node("World/EntityRoot")
func P(id) -> Player: return roster().get_body(id)
func hud(n) -> Node: return get_tree().current_scene.get_node("HudLayer/HudRoot/" + n)
func chat() -> ChatSystem: return ChatSystem.find_for(self)
func roster() -> PlayerRoster: return PlayerRoster.find_for(self)
func H(p) -> HealthComponent: return HealthComponent.find_in(p)
func K(p) -> KnockComponent: return KnockComponent.find_in(p)
func I(p) -> InventoryComponent: return InventoryComponent.find_in(p)
func item(n) -> ItemData: return load("res://src/resources/item_definitions/%s.tres" % n)
func last() -> String: return heard[-1] if heard else ""
func key(code: int, unicode := 0, pressed := true, echo := false) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.unicode = unicode; e.pressed = pressed; e.echo = echo
	Input.parse_input_event(e); await get_tree().process_frame
func type(text: String) -> void:
	for c in text: await key(c.to_upper().unicode_at(0), c.unicode_at(0)); await key(c.to_upper().unicode_at(0), 0, false)
func cmd(text: String) -> String:
	heard.clear(); chat().send(text); await w(0.15); return " | ".join(heard)

func sp() -> void:
	await w(3.0)
	var p := P(1); var box: ChatBox = hud("ChatBox"); var edit: LineEdit = box.line_edit
	ok("singleplayer has a roster of one", roster().get_players().size() == 1 and p != null)
	ok("no player list or name tag", !hud("PlayerList").visible and !OverheadComponent.find_in(p).visible)
	# --- opening and typing
	await key(KEY_SLASH, 47)
	ok("slash opens an empty chat", edit.visible and edit.text == "" and p.is_typing and edit.has_focus())
	await key(KEY_SLASH, 47, true, true); ok("holding slash types nothing", edit.text == "")
	await key(KEY_SLASH, 0, false)
	var from := p.global_position; var slot := I(p).selected_hotbar_index
	Input.action_press("move_forward"); await key(KEY_SPACE, 32); await type("q3`e"); await key(KEY_TAB); await w(0.4)
	ok("keys are letters (%s)" % edit.text, edit.text == " q3`e")
	ok("typing doesn't move, jump, drop, select or open", p.global_position.distance_to(from) < 0.3 and I(p).selected_hotbar_index == slot and !p.is_inventory_open)
	Input.action_release("move_forward")
	await key(KEY_ESCAPE); await key(KEY_ESCAPE, 0, false); await w(0.1)
	ok("escape closes only the chat", !edit.visible and !p.is_typing and !get_tree().paused and !hud("../../PauseLayer/PauseRoot/PauseMenu").visible)
	await key(KEY_SLASH, 47); await key(KEY_SLASH, 0, false); heard.clear()
	await type("hi"); await key(KEY_ENTER); await key(KEY_ENTER, 0, false); await w(0.1)
	ok("enter sends and closes (%s)" % last(), last() == "Solo: hi" and !edit.visible)
	ok("line shown", box.lines.get_child_count() == 1 and box.lines.get_child(0).get_parsed_text() == "Solo: hi")
	chat().send("[b]x[/b]"); await w(0.1)
	ok("tags stay text", box.lines.get_child(1).get_parsed_text() == "Solo: [b]x[/b]")
	await key(KEY_ESCAPE); await w(0.1); ok("escape still pauses", get_tree().paused); await key(KEY_ESCAPE, 0, false); await key(KEY_ESCAPE); await w(0.1); ok("and resumes", !get_tree().paused)
	# --- commands
	ok("unknown", (await cmd("/nope")).begins_with("There is no command"))
	var help := await cmd("/help"); say(help); ok("help lists commands, not kick", help.contains("/fling") and !help.contains("/kick"))
	ok("usage", (await cmd("/fling")) == "Usage: /fling <player|all>")
	var had := I(p).count_item(item("log"))
	say(await cmd("/give log 5")); ok("give me", I(p).count_item(item("log")) == had + 5)
	say(await cmd("/give solo raw_fish")); ok("give by name", I(p).count_item(item("raw_fish")) == 1)
	say(await cmd("/give me banana")); ok("wrong item lists items", last().begins_with("Items:") and last().contains("stone") and !last().contains("unarmed"))
	say(await cmd("/give stone 9999")); ok("amount capped", I(p).count_item(item("stone")) <= 640)
	H(p).apply_damage(40); say(await cmd("/heal")); ok("heal", H(p).health == 100)
	say(await cmd("/god")); H(p).apply_damage(40); ok("god", H(p).health == 100)
	say(await cmd("/god")); H(p).apply_damage(10); ok("god off", H(p).health < 100)
	var clock := DayNightComponent.find_for(self)
	say(await cmd("/time night")); ok("night", clock.is_night() and clock.get_day() == 1)
	say(await cmd("/time day")); ok("next day", !clock.is_night() and clock.get_day() == 2)
	say(await cmd("/day 5")); ok("day 5", !clock.is_night() and clock.get_day() == 5)
	say(await cmd("/time")); ok("time usage", last().begins_with("Usage"))
	say(await cmd("/time midnight"))
	say(await cmd("/spawn zombie 3")); var sp_c := chat().zombie_spawner
	ok("zombies out (%d)" % sp_c.count_zombies(), sp_c.count_zombies() >= 1)
	say(await cmd("/spawn zombie 500")); ok("never over the cap (%d)" % sp_c.count_zombies(), sp_c.count_zombies() <= sp_c.total_cap)
	say(await cmd("/killall zombies")); ok("all dead", sp_c.count_zombies() == 0)
	say(await cmd("/keepinventory on")); ok("keep inventory", chat().rules.keep_inventory)
	say(await cmd("/keepinventory off")); ok("rule off", !chat().rules.keep_inventory)
	var y := p.global_position.y; say(await cmd("/fling me")); await w(1.5)
	ok("flung up (%.1f m)" % (p.global_position.y - y), p.global_position.y - y > 20.0)
	await w(5.5); say(await cmd("/heal")); await w(4.5)
	say(await cmd("/god")); ok("god mode on", p.is_god)
	say(await cmd("/fling me")); ok("no fling while flying", last().contains("not possible"))
	y = p.global_position.y; Input.action_press("jump"); await w(1.5); Input.action_release("jump")
	ok("flies up (%.1f m)" % (p.global_position.y - y), p.global_position.y - y > 15.0)
	y = p.global_position.y; await w(1.0); ok("hovers", absf(p.global_position.y - y) < 0.2)
	var hunger := HungerComponent.find_in(p); var food := hunger.hunger; var stamina := StaminaComponent.find_in(p)
	stamina.drain(50); await w(2.0); ok("no hunger or stamina drain", hunger.hunger == food and stamina.stamina == stamina.max_stamina)
	await cmd("/time night"); await cmd("/spawn zombie 1"); await w(3.0)
	var zombie: Node = root().get_children().filter(func(n): return n is Zombie and !n.is_dead)[0]
	var senses := SensesComponent.find_in(zombie)
	SensesComponent.make_noise(p, p.global_position, 200.0); ok("zombies don't hear a god", senses.target == null)
	p.is_god = false; SensesComponent.make_noise(p, p.global_position, 200.0); ok("but hear it otherwise", senses.target == p)
	p.is_god = true; await w(0.3); ok("and forget a god", senses.target == null)
	await cmd("/killall zombies")
	y = p.global_position.y; Input.action_press("crouch"); await w(0.5); Input.action_release("crouch")
	ok("flies down", p.global_position.y < y - 3.0)
	Input.action_press("jump"); await w(1.5); Input.action_release("jump")
	var full := H(p).health; say(await cmd("/god")); await w(6.0)
	ok("god off high up: lands unhurt", !p.is_god and p.is_on_floor() and H(p).health == full)
	await cmd("/god"); say(await cmd("/kill")); await w(0.2); ok("killed through god", p.is_dead and !p.is_god)
	say(await cmd("/fling me")); ok("not while dead", last().contains("not possible"))
	get_tree().quit()

func host() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0)
	Events.host_play_requested.emit()
	while roster().get_players().size() < 2: await w(0.1)
	var c: int = multiplayer.get_peers()[0]
	await w(5.0)
	var me := P(1); var them := P(c)
	ok("same name gets a number (%s)" % roster().get_info(c).player_name, roster().get_info(c).player_name == "sam (2)")
	ok("join announced", heard.has("sam (2) joined the game"))
	var rows: Node = hud("PlayerList").rows
	ok("player list: host first, labelled", hud("PlayerList").visible and rows.get_child_count() == 2 and rows.get_child(0).name_label.text == "Sam" and rows.get_child(0).role_label.text == "HOST" and !rows.get_child(1).role_label.visible)
	var over := OverheadComponent.find_in(them); var tag: NameTagComponent = over.get_node("NameTagComponent"); var popup: HeadPopupComponent = over.get_node("HeadPopupComponent")
	ok("name tag on the other, not on me", tag.text == "sam (2)" and tag.visible and !OverheadComponent.find_in(me).visible)
	var a = await ask(c, "names"); ok("client sees both names (%s)" % [a], a == ["Sam", "sam (2)", "Sam", true])
	# --- chat
	heard.clear(); await ask(c, "say hello  there"); ok("client's message arrives cleaned", last() == "sam (2): hello there")
	ok("popup above its head", popup.visible and popup.text == "hello there")
	await ask(c, "say second"); ok("new popup replaces the old one", popup.text == "second")
	chat().send("hey"); await w(0.4)
	a = await ask(c, "heard"); ok("client hears both, sees my popup (%s)" % [a], a[0].has("Sam: hey") and a[0].has("sam (2): second") and a[1] == "hey" and !a[2])
	await w(6.5); ok("popup fades", !popup.visible)
	heard.clear(); await ask(c, "spam"); await w(0.5); ok("spam is cut (%d of 30)" % heard.size(), heard.size() >= 4 and heard.size() <= 7)
	await w(5.0)
	# --- permissions
	a = await ask(c, "cmd /give log 5"); ok("client refused (%s)" % [a], str(a).contains("Only the host and operators"))
	a = await ask(c, "cmd /list"); ok("client may list (%s)" % [a], str(a).contains("Sam [host]"))
	say(await cmd("/op sam (2)")); ok("op by a name with spaces", roster().get_info(c).is_operator); await w(0.3)
	ok("op label", rows.get_child(1).role_label.visible and rows.get_child(1).role_label.text == "OP")
	var had := I(them).count_item(item("log")); await ask(c, "cmd /give log 5"); ok("op gives itself", I(them).count_item(item("log")) == had + 5)
	a = await ask(c, "count log"); ok("client sees the logs (%s)" % [a], a == had + 5)
	a = await ask(c, "cmd /kick sam"); ok("op can't kick the host (%s)" % [a], str(a).contains("can't be thrown out"))
	a = await ask(c, "cmd /op sam"); ok("op can't op", str(a).contains("Only the host can"))
	say(await cmd("/deop sam (2)")); await w(1.5)
	a = await ask(c, "cmd /give log 1"); ok("deop works", str(a).contains("Only the host and"))
	a = await ask(c, "cmd /god"); ok("god is the host's only (%s)" % [a], str(a).contains("Only the host can"))
	say(await cmd("/god sam (2)")); await w(0.5); ok("client is told", them.is_god and await ask(c, "god") == true)
	say(await cmd("/god sam (2)")); await w(0.5); ok("and told it ended", !them.is_god and await ask(c, "god") == false)
	# --- moving a client
	place.rpc_id(c, me.global_position + Vector3(12, 1, 0)); await w(1.0)
	say(await cmd("/tp sam (2) me")); await w(0.6); ok("tp client to me (%.1f m)" % them.global_position.distance_to(me.global_position), them.global_position.distance_to(me.global_position) < 2.5)
	var y := them.global_position.y; say(await cmd("/fling sam (2)")); await w(1.5); ok("client flung (%.1f m)" % (them.global_position.y - y), them.global_position.y - y > 20.0)
	heard.clear(); await w(6.0); ok("the fall knocks it down, announced", K(them).is_down() and heard.has("sam (2) was knocked down"))
	await w(0.2); ok("tag red and lower", tag.modulate == tag.knocked_color and over._height < 2.0)
	say(await cmd("/heal sam (2)")); ok("heal revives (%d)" % H(them).health, !K(them).is_down() and H(them).health == 100); await w(4.5)
	ok("tag back to its color", tag.modulate == roster().get_info(c).get_color())
	H(them).apply_damage(1000); await w(0.3); heard.clear(); say(await cmd("/kill sam (2)")); ok("kill while knocked, announced", them.is_dead and last().contains("killed") and heard.has("sam (2) died"))
	ok("no tag on the dead", !tag.visible if await frame() else false)
	# --- late joiner, kick and ban
	say("late joiner window"); while roster().get_players().size() < 3: await w(0.1)
	var l := 0
	for i in roster().get_players(): if i.id != 1 and i.id != c: l = i.id
	ok("late name cleaned (%s)" % roster().get_info(l).player_name, roster().get_info(l).player_name == "Bob Lee"); await w(4.0)
	a = await ask(l, "names"); ok("late joiner sees everyone (%s)" % [a], a.slice(0, 3) == ["Sam", "sam (2)", "Bob Lee"])
	heard.clear(); say(await cmd("/ban bob")); ok("ban by the beginning of a name", heard.has("Bob Lee was banned") and roster().get_info(l) == null)
	await w(2.5); ok("banned peer is gone, no 'left' line", !multiplayer.get_peers().has(l) and P(l) == null and !heard.has("Bob Lee left the game"))
	while multiplayer.get_peers().size() < 2: await w(0.1)
	await w(3.0); ok("banned install can't come back", multiplayer.get_peers().size() == 1 and roster().get_players().size() == 2)
	say(await cmd("/unban")); ok("unban lists", last().contains("Bob Lee")); say(await cmd("/unban bob lee")); ok("unbanned", roster().get_banned_names().is_empty())
	heard.clear(); say(await cmd("/kick sam (2)")); await w(2.5); ok("kicked", multiplayer.get_peers().is_empty() and heard.has("sam (2) was kicked"))
	get_tree().quit()
func frame() -> bool: await w(0.2); return true
func ask(id: int, what: String) -> Variant:
	answers.erase(what); question.rpc_id(id, what)
	for i in 60:
		await w(0.1)
		if answers.has(what): return answers[what]
	return "no answer"

func client() -> void:
	join()
	await w(1.0)
	while true: # stay until the host is done
		await w(0.5)
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			say("disconnected"); break
	if role == "late" and OS.get_environment("T_AGAIN") == "":
		await w(1.0); join(); await w(6.0)
	get_tree().quit()
func join() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", 7799); multiplayer.multiplayer_peer = e
@rpc("any_peer") func question(what: String) -> void:
	var out: Variant = true
	if what == "names":
		var h: OverheadComponent = OverheadComponent.find_in(P(1))
		out = roster().get_players().map(func(i): return i.player_name) + [h.get_node("NameTagComponent").text, hud("PlayerList").visible]
	elif what.begins_with("say "): chat().send(what.substr(4)); await w(0.3)
	elif what == "heard":
		out = [heard, OverheadComponent.find_in(P(1)).get_node("HeadPopupComponent").text, OverheadComponent.find_in(P(multiplayer.get_unique_id())).get_node("HeadPopupComponent").visible]
	elif what == "spam": for i in 30: chat().send("spam %d" % i)
	elif what.begins_with("cmd "): out = await cmd(what.substr(4)); await w(0.3); out = " | ".join(heard)
	elif what == "god": out = P(multiplayer.get_unique_id()).is_god
	elif what.begins_with("count "): out = I(P(multiplayer.get_unique_id())).count_item(item(what.substr(6)))
	answer.rpc_id(1, what, out)
@rpc("any_peer") func answer(what: String, out: Variant) -> void: answers[what] = out
@rpc("any_peer") func place(at: Vector3) -> void: P(multiplayer.get_unique_id()).global_position = at

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n]); say("shot " + n)
func shost() -> void:
	var e := ENetMultiplayerPeer.new(); e.create_server(7799); multiplayer.multiplayer_peer = e
	await w(2.0); await shot("1_menu")
	hud("MainMenu").visible = false; Events.host_play_requested.emit()
	while roster().get_players().size() < 2: await w(0.2)
	await w(6.0)
	var c: int = multiplayer.get_peers()[0]; var me := P(1)
	place.rpc_id(c, me.global_position + me.global_basis.z * 5.0); await w(4.0)
	await ask(c, "say Hello, this is a longer message to see how the popup wraps above the head"); chat().send("Hi there"); chat().send("/list"); await w(2.0)
	await shot("2_talk")
	hud("ChatBox")._open(); hud("ChatBox").line_edit.text = "/give log 5"; await w(1.0); await shot("3_open"); hud("ChatBox")._close()
	H(P(c)).apply_damage(1000); await w(4.0); await shot("4_knocked")
	get_tree().quit()
