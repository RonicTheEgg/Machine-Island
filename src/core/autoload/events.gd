extends Node
## Global event bus. Signals here are local to one peer; use RPCs for anything
## other players need to know about.

## Emitted when this peer has authenticated with the NodeTunnel relay.
signal relay_authenticated
## Emitted on the hosting peer once its NodeTunnel room is open.
signal room_hosted(room_id : String)
## Emitted on the hosting peer when it presses Play, to start the world.
signal host_play_requested
## Emitted on every peer when its world starts: the seed is known and the level is
## about to be built.
signal world_started
## Emitted on a joining peer once it is connected to the host's room.
signal room_joined(room_id : String)
## Emitted on this peer when the relay reports an error (failed auth, host or join).
signal network_error(message : String)
## Emitted on this peer when its room session ends unexpectedly (host left,
## relay connection lost). The game returns to the main menu.
signal session_ended(reason : String)
## Emitted (deferred) on this peer when its own player is in the tree and ready,
## so HUD scenes can bind to it without knowing where it lives.
signal local_player_ready(player : Player)
## Emitted on this peer when its own player dies.
signal local_player_died
## Emitted on this peer when its own player is alive again.
signal local_player_respawned
## Emitted on this peer when its own player is knocked down (multiplayer only).
signal local_player_knocked
## Emitted on this peer when its own player has been revived and stood up.
signal local_player_revived
## Emitted on this peer when the inventory screen opens or closes.
signal inventory_toggled(is_open : bool)
## Emitted on this peer when the chat's text field opens or closes.
signal chat_toggled(is_open : bool)
## Emitted on this peer when the pause menu opens or closes.
signal pause_toggled(is_paused : bool)
