# Machine Island

Co-op multiplayer survival game. Godot 4.8, GDScript. Read docs/architecture.md, docs/design.md and docs/todo.md before changing structure or adding files. If they disagree with the code, the code wins; tell me.

## Architecture rules

- Composition: entities HAVE components, they are not subclasses. Reusable components live in res://common/components/ and do one small job. Don't add logic directly to a root entity script.
- Call down, signal up. Siblings never talk directly.
- Find components by type with a typed static find_in(node) on each component. Null-check the result.
- Global events go through the Events autoload. Signals are local to one peer; use RPCs for anything other players need.
- Data lives in Resources (class_name + @export vars). Item definitions: res://src/resources/item_definitions/.

## Multiplayer

- NodeTunnel relay via NetworkHandler. Server-authoritative for damage, death, drops and spawning. Clients request, the server decides.
- Say whether code runs on the server, client, or both. Guard one-shot signals like died.
- UI scenes under HudRoot are gated by is_local.

## Code style

- class_name and extends on the same line.
- Order: annotations, class_name/extends, doc comment, signals, enums, constants, @export, public vars, private vars, @onready, \_init, \_enter_tree, \_ready, other built-ins, public methods, private methods.
- Typed GDScript everywhere.

## Git

- Never commit to main. Branch prefixes: feature/, patch/, asset/. One task per branch, small commits, pull request to main.
- Binary assets (Kenney packs) are in Git LFS. Never commit large binaries as normal files. Commit .uid files.
- Version is X.Y.Z-S in project settings. Tag releases vX.Y.Z-stage.

## Working style

- Propose a plan before editing. Make one system at a time. Show git diff before committing.
- When a system is finished, add a short summary to docs/architecture.md and tick docs/todo.md.
