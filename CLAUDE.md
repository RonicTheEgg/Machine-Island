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
- Version is X.Y.Z-S in project settings (currently 0.44.7-dev). Full rules are in docs/architecture.md.
  - X major (big updates, releases), Y minor (added features), Z patch (fixes), S stage tag.
  - Tags: -dev prototype with core movements and grayboxes, -alpha core gameplay done and major mechanics being added, -beta filling out assets, levels and balancing, -rc release candidates for 1.0.0, -demo builds with less content, -ptr post launch multiplayer testing.
  - Every patch, feature or release increments the version: patch Z+1, feature Y+1 (Z resets to 0), release or big update X+1 (Y and Z reset to 0). Example: 0.5.12-alpha.
  - Tag releases vX.Y.Z-stage.

## Workflow

Claude Code does everything: design questions, code, tests, docs and git. The claude.ai project chat is for planning and workflow questions; it writes game code only if I ask.

### Commands

- "Batch 136, 66, 98" (todo numbers) or "Next feature" (first open item in docs/todo.md): regular mode, the default.
- "Turbo batch ..." or "Turbo next feature": turbo mode, for that batch only. Never use turbo unless I say the word.

### Every batch

1. Check that the last work is committed and pushed and that main is up to date. If not, tell me and stop.
2. Read the code involved, then ask me all the design questions for every item at once. Don't write code until I answer.
3. Build each item on its own feature/, patch/ or asset/ branch off main. If one item needs another, branch from it and ship them in that order. Don't edit docs/ or the version yet.
4. Merge the branches into a local test/batch branch (never pushed), run only the affected suites (tools/README.md), one at a time, and fix what the batch broke. A failure that also happens without the batch goes in docs/todo.md, not fixed.
5. Leave test/batch checked out and give me one playtest checklist for two game windows. Say what wasn't tested.
6. Make my changes on the item's own branch, rebuild test/batch and retest.

### Regular mode

One session builds the items one after another. No subagents unless I ask.

### Turbo mode

- Build independent items in parallel with `builder` agents, at most 3 at once. Items that touch the same files run one after another. A single feature is built by one builder.
- Have a `reviewer` agent check every branch before testing, and send real problems back to be fixed.

### Shipping

- "Ship it": one item at a time. Bring its branch up to date with main, update docs/ (short summary in architecture.md, decisions in design.md, delete the item from todo.md, add newly noticed fixes; numbers are never reused), set the new version, show me the diff summary, commit, push and give me the pull request link. Wait for "Merged".
- "Merged": check out main, pull, then ship the next item. After the last one, delete test/batch.
- A bug or small patch I bring directly: patch/ branch, same docs and version rules.

### Always

- Make one system per item and per branch.
- Never generate or synthesize sound effects. Ask me for missing ones.
- Never leave a debug start_time in map.tscn or a typed world_seed in game_rules.tres. Tell me to reload changed .tscn/.tres in Godot without saving over them.
- Say what wasn't tested.
- Answer directly.
- Point out multiplayer sync problems early.
- Ask before assuming undecided design details.
- Convert new sound effects as docs/architecture.md (Sound) says, then tell me to delete the originals. Remind me to add skipped or later sounds when their feature arrives.
- Check that new binary file types are in Git LFS.
