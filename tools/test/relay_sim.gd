extends MultiplayerPeerExtension
# A direct ENet connection with the NodeTunnel relay's limits on what each peer receives from this one:
# 64 KiB/s in 250 ms windows, over that packets are dropped (reliable ones too), and more than 20 dropped
# reliable packets (minus one per second) end that peer's session: nothing reaches it anymore.
# Numbers from relay-server, src/limits.rs and src/udp/sessions.rs. The real relay applies them to every
# peer; here only the peer that uses this class (the host) is limited.
const WINDOW_MS := 250
const PER_WINDOW := 16384
const OVERHEAD := 32 + 9
const MAX_VIOLATIONS := 20
var enet: ENetMultiplayerPeer
var target := 0
var mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var lose := 0     # drop this many of the next reliable packets that hold an item batch
var stats := {}   # peer: {start, used, violations, decay, dead, total, packets, reliable, dropped, peak}
func setup(e: ENetMultiplayerPeer) -> void:
	enet = e
	enet.peer_connected.connect(func(id): peer_connected.emit(id))
	enet.peer_disconnected.connect(func(id): peer_disconnected.emit(id))
func stat(id: int) -> Dictionary:
	if !stats.has(id): stats[id] = {start = 0, used = 0, violations = 0, decay = Time.get_ticks_msec(), dead = false, total = 0, packets = 0, reliable = 0, dropped = 0, peak = 0}
	return stats[id]
func reset() -> void:
	for id in stats: stats[id].total = 0; stats[id].packets = 0; stats[id].reliable = 0; stats[id].dropped = 0; stats[id].peak = 0
func line(id: int, seconds: float) -> String:
	var s := stat(id)
	return "%.1f KiB/s average, %.1f of 16 KiB in the worst window, %d packets (%d reliable), %d dropped, %s" % [s.total / 1024.0 / seconds, s.peak / 1024.0, s.packets, s.reliable, s.dropped, "SESSION ENDED" if s.dead else "alive"]
func _put_packet_script(buffer: PackedByteArray) -> Error:
	var s := stat(target); var now := Time.get_ticks_msec()
	if s.dead: return OK
	while now - s.decay >= 1000: s.decay += 1000; s.violations = maxi(s.violations - 1, 0)
	if now - s.start > WINDOW_MS: s.start = now; s.used = 0
	var size := buffer.size() + OVERHEAD
	if s.used > 0 and s.used + size > PER_WINDOW:
		s.dropped += 1
		if mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE:
			s.violations += 1
			if s.violations > MAX_VIOLATIONS: s.dead = true
		return OK
	if lose > 0 and mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE:
		lose -= 1; return OK
	s.used += size; s.total += size; s.packets += 1; s.peak = maxi(s.peak, s.used)
	if mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE: s.reliable += 1
	enet.set_target_peer(target); enet.transfer_mode = mode
	return enet.put_packet(buffer)
func _get_packet_script() -> PackedByteArray: return enet.get_packet()
func _get_available_packet_count() -> int: return enet.get_available_packet_count()
func _get_max_packet_size() -> int: return 1 << 24
func _get_packet_channel() -> int: return 0
func _get_packet_mode() -> MultiplayerPeer.TransferMode: return enet.get_packet_mode()
func _get_packet_peer() -> int: return enet.get_packet_peer()
func _get_transfer_channel() -> int: return 0
func _set_transfer_channel(_c: int) -> void: pass
func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return mode
func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void: mode = m
func _set_target_peer(id: int) -> void: target = id
func _is_server() -> bool: return true
func _is_server_relay_supported() -> bool: return true
func _poll() -> void: enet.poll()
func _close() -> void: enet.close()
func _disconnect_peer(id: int, force: bool) -> void: enet.disconnect_peer(id, force)
func _get_unique_id() -> int: return 1
func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return enet.get_connection_status()
func _set_refuse_new_connections(_e: bool) -> void: pass
func _is_refusing_new_connections() -> bool: return false
