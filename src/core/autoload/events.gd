extends Node
## Global event bus. Signals here are local to one peer; use RPCs for anything
## other players need to know about.

## Emitted when this peer has authenticated with the NodeTunnel relay.
signal relay_authenticated
## Emitted on the hosting peer once its NodeTunnel room is open.
signal room_hosted(room_id : String)
## Emitted on a joining peer once it is connected to the host's room.
signal room_joined(room_id : String)
## Emitted on this peer when the relay reports an error (failed auth, host or join).
signal network_error(message : String)
## Emitted on this peer when its room session ends unexpectedly (host left,
## relay connection lost). The game returns to the main menu.
signal session_ended(reason : String)
