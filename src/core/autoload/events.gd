extends Node
## Global event bus. Signals here are local to one peer; use RPCs for anything
## other players need to know about.

## Emitted on the hosting peer once its NodeTunnel room is open.
signal room_hosted(room_id : String)
