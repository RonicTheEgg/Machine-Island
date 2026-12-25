# Machine Island

Co-op multiplayer survival game. Godot 4.8, GDScript. Read docs/architecture.md, docs/design.md and docs/todo.md before changing structure or adding files. If they disagree with the code, the code wins; tell me.

## Architecture rules

- Composition: entities HAVE components, they are not subclasses. Reusable components live in res://common/components/ and do one small job. Don't add logic directly to a root entity script.
- Call down, signal up. Siblings never talk directly.
- Find components by type with a typed static find_in(node) on each component. Null-check the result.
- Global events go through the Events autoload. Signals are local to one peer; use RPCs for anything other players need. Nodes inside the level send with `rpc_id()` to `NetworkHandler.world_peers`, never `.rpc()`.
- Data lives in Resources (class_name + @export vars). Item definitions: res://src/resources/item_definitions/.

## Multiplayer

- NodeTunnel relay via NetworkHandler. Server-authoritative for damage, death, drops and spawning. Clients request, the server decides.
- Say whether code runs on the server, client, or both. Guard one-shot signals like died.
- The server owns every inventory. Anything a player does with items is an action registered with InventorySyncComponent (`predict` for the owner, `perform` on the server); other server code changes the InventoryComponent directly. Details: docs/architecture.md, Inventory authority.
- UI scenes under HudRoot are gated by is_local.
- NodeTunnel 1.2.0_beta: one channel (0) only; UNRELIABLE_ORDERED is sent as unreliable.
- The relay caps traffic to each peer at 64 KiB/s and silently drops packets over the cap, reliable ones too. Keep sync small: synchronizers at most 20 Hz (replication_interval 0.05), On Change for rarely changing or resting properties, an RPC per event instead of per-frame state. Check the budget before adding a synced entity. Details: docs/architecture.md, NodeTunnel transport and relay limits.

## Code style

- class_name and extends on the same line.
- Order: annotations, class_name/extends, doc comment, signals, enums, constants, @export, public vars, private vars, @onready, \_init, \_enter_tree, \_ready, other built-ins, public methods, private methods.
- Typed GDScript everywhere.

## Shared skill guides

- Before writing code, read the matching guide listed in E:\GameDev\skills\README.md (only the one the task needs). If that folder isn't connected to the chat, ask for it.
- This file and docs/ win over the guides. In particular: networking is NodeTunnel (not the guides' ENet), in-level sends use `rpc_id()` to `NetworkHandler.world_peers`, the relay limits apply, and testing is `tools/test/run.py` (not the guides' own test scripts).

## Git

- Never commit to main. Branch prefixes: feature/, patch/, asset/. One task per branch, small commits, pull request to main.
- Binary assets (Kenney packs) are in Git LFS. Never commit large binaries as normal files. Commit .uid files.
- Version is X.Y.Z-S in project settings (currently 0.43.0-dev). Full rules are in docs/architecture.md.
  - X major (big updates, releases), Y minor (added features), Z patch (fixes), S stage tag.
  - Tags: -dev prototype with core movements and grayboxes, -alpha core gameplay done and major mechanics being added, -beta filling out assets, levels and balancing, -rc release candidates for 1.0.0, -demo builds with less content, -ptr post launch multiplayer testing.
  - Every patch, feature or release increments the version: patch Z+1, feature Y+1 (Z resets to 0), release or big update X+1 (Y and Z reset to 0). Example: 0.5.12-alpha.
  - Tag releases vX.Y.Z-stage.

## Working style

- Tests: `tools/README.md`. Run `python tools/test/run.py knock`, `death`, `block`, `items`, `inventory`, `daynight`, `chat`, `food`, `forage`, `loot`, `seed`, `settings`, `swim` and `zombies` after changing player, health, hunger, death, knock, block, item, building, campfire, loot, plant, status effect, terrain, world start, day and night, zombie or networking code, and say what was and wasn't covered (never the real relay).
- Ask me a series of questions before a new feature, then start without proposing a plan. Make one system at a time. Show git diff before committing.
- When a system is finished, add a short summary to docs/architecture.md, delete its item from docs/todo.md (numbers are never reused), add newly noticed fixes there, and bump the version (update the version line at the top of each doc; I set it in project settings and commit).
