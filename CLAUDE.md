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
- Version is X.Y.Z-S in project settings (currently 0.43.1-dev). Full rules are in docs/architecture.md.
  - X major (big updates, releases), Y minor (added features), Z patch (fixes), S stage tag.
  - Tags: -dev prototype with core movements and grayboxes, -alpha core gameplay done and major mechanics being added, -beta filling out assets, levels and balancing, -rc release candidates for 1.0.0, -demo builds with less content, -ptr post launch multiplayer testing.
  - Every patch, feature or release increments the version: patch Z+1, feature Y+1 (Z resets to 0), release or big update X+1 (Y and Z reset to 0). Example: 0.5.12-alpha.
  - Tag releases vX.Y.Z-stage.

## Workflow

Two Claudes work on this folder. The project chat (claude.ai) designs and writes the code. Claude Code on my PC tests, fixes and does git. `docs/handoff.md` (ignored by git) carries the work from one to the other.

### Project chat

- "Work on next feature" means the first open item in docs/todo.md, from the top. Name it and ask your questions about it, then build it without proposing a plan.
- Before writing, check that the last work is committed and that I'm on an up to date main. If not, tell me.
- Write the code to my folder. Don't install Godot, run tests or render screenshots.
- Finish the docs too: a short summary in docs/architecture.md, what was decided in docs/design.md, delete the item from docs/todo.md (numbers are never reused), add newly noticed fixes there, and set the new version in the version lines.
- Replace docs/handoff.md with: the todo number and name, the branch name, the files changed, what it should do, the test suites that cover it (tools/README.md), new test checks still to write, what I check in game, the version and the commit message.
- Then give me the steps to do in Claude Code, ready to paste.

### Claude Code

- "Run the handoff": read docs/handoff.md. If I'm on main, create its branch (the uncommitted changes move with it). Write the listed test checks, run only the listed suites, and fix what this change broke. A failure that also happens without the change goes in docs/todo.md, not fixed. Then tell me briefly what passed, what you fixed and what to check in game. Don't ask the design questions again.
- "Ship it": check that project.godot has the handoff's version (I set it), show me the git diff summary, commit with the handoff's message, push and give me the pull request link. Never commit to main.
- "Merged": check out main and pull.
- If a fix changes how something works, update docs/ to match.
- A bug or small patch that I bring to you directly: do it here, on a patch/ branch, with the same docs and version rules.

### Both

- Make one system at a time.
- Never generate or synthesize sound effects. Ask me for missing ones.
- Never leave a debug start_time in map.tscn or a typed world_seed in game_rules.tres. Tell me to reload changed .tscn/.tres in Godot without saving over them.
- Say what wasn't tested.
- Answer directly.
