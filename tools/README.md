# tools

Test scripts for Machine Island. Not part of the game: `tools/.gdignore` hides this folder from Godot, so nothing here is imported or exported.

## Requirements

- Python 3.9 or newer (standard library only; Pillow is optional, for contact sheets).
- A Godot 4.8 binary. Pass it with `--godot PATH` or set `GODOT`. On Windows use the console exe (`..._console.exe`) so output reaches the logs.
- Rendered runs (`shots`, `death-shots`, `stamina-shots`, `swim-shots`, `preview`) need a display. On Linux without one the runner uses `xvfb-run`.

## Run

```
python tools/test/run.py knock          # knocked state, bleed, crawl, revive, carry, struggle, give up, respawn, late joiner
python tools/test/run.py death          # death, drops, respawn, spawn spots, keep inventory, packet budget, lost death packet
python tools/test/run.py stamina        # sprint drain, refill, exhaustion, bar, respawn, knock, nothing spent on other peers
python tools/test/run.py swim           # floating, swimming, the underwater filter, drowning, the current, floating items, knocked and towed players
python tools/test/run.py block          # blocking, parrying, guard break, counter hit, right click shared with carrying
python tools/test/run.py items          # merging, item sync, lost batches, late joiner, traffic under simulated relay limits
python tools/test/run.py inventory      # double click, dragging, held drop key, host authority, refused and forged actions, lost packets, races, traffic
python tools/test/run.py daynight       # clock, sun and moon light, night glow, day label, same time on every peer, late joiner
python tools/test/run.py food           # hunger, starving, eating, potions, placing a campfire, fuel, the stand, cooking, breaking, refused requests, late joiner
python tools/test/run.py raft           # choosing and placing the raft, boarding, paddling, shores, current, breaking, zombies, two riders, lost keys, late joiner, traffic
python tools/test/run.py raft-shots     # the paddling pose from another peer and in first person
python tools/test/run.py loot           # container and zombie drops, rare chests, crystals, opened and picked up by a client, death, late joiner
python tools/test/run.py harvest        # the sounds of punches, wrong and right tools on trees and rocks, here and on a client
python tools/test/run.py forage         # wild plants: where they grow, picking, regrowing, seeds, bushes, mushroom effects, luck, health bar trail, client, late joiner
python tools/test/run.py seed           # typed and random seeds, spawn point, mountains and lakes on 60 islands, isolated islands, statues, collision, far trees, solid chunks around far players, nothing before Play, the same island on every peer, late joiner
python tools/test/run.py chat           # names, player list, name tags, typing, popups, commands, permissions, kick and ban
python tools/test/run.py zombies        # graves, night count, emerging, hearing, chase, attacks and blocks, tools, drops, burrowing, swimming and drowning in deep water, pushing items, every peer, late joiner
python tools/test/run.py shots          # knocked-state screenshots (host + client)
python tools/test/run.py death-shots    # death screen screenshots
python tools/test/run.py stamina-shots  # stamina bar screenshots (full, half, exhausted)
python tools/test/run.py swim-shots     # swimming screenshots, first and third person
python tools/test/run.py block-shots    # first-person guard and parry screenshots
python tools/test/run.py food-shots     # ghost, campfire, stand, night, eating screenshots
python tools/test/run.py inventory-shots # the hint under the inventory and a dragged stack
python tools/test/run.py loot-shots     # crystals by day, by night and in the hand
python tools/test/run.py forage-shots   # every plant, the items in the hand and on the ground
python tools/test/run.py seed-shots     # isolated islands, statues, rare chests, four islands from above and from the spawn
python tools/test/run.py chat-shots     # menu, name tag, popup, open chat, knocked tag
python tools/test/run.py settings       # graphics presets, the level and lights following them, the config file
python tools/test/run.py settings-shots # Low, Medium and High screenshots
python tools/test/run.py perf           # what each script costs in a heavy scene (own scratch copy, every _process timed)
python tools/test/run.py preview --anims fall/lying,crawling/crawl --view side
python tools/test/run.py sync           # only refresh the scratch copy
```

Options: `-v` prints every PASS line, `--dest` sets the scratch copy (default: temp folder), `--out` sets logs and screenshots, `--no-scan` skips the editor re-scan, `--exclude assets` leaves a folder out of the copy. The exit code is 1 if any check fails or a script error appears.

`preview` renders every animation in `assets/animations/entities/player/` on the player model when `--anims` is empty. It writes frames at 0, 33, 66 and 100 % and, with Pillow, `sheet_*.png`. Use it after importing new Mixamo clips.

## How it works

1. The runner copies the project to a scratch folder. Only changed files are copied on later runs. The first run imports everything, which can take minutes.
2. In the copy only, it adds a test autoload (`res://_test/suite.gd`), makes `NetworkHandler` skip the relay when `T_ROLE` is set, sets the world seed to 0 (the editor's island) and, except for `seed`, keeps the level's own spawn point, and switches off the `Input.mouse_mode` checks in the revive, carry, give-up, block, tool, eat, build and campfire components (headless Godot can't capture the mouse).
3. It starts one Godot process per role (`T_ROLE`): `sp`, `host`, `client` and `late`. Host and client talk over direct ENet on port 7799. The late joiner starts when the host log reaches a trigger line.
4. Suites print `[role] PASS name` and `[role] FAIL name`. The runner also reports `ERROR` and `SCRIPT ERROR` lines, ignoring relay and shutdown noise.

The real project is never modified.

## Adding a check

Edit `tools/test/knock.gd`, `death.gd`, `stamina.gd`, `swim.gd`, `block.gd`, `inventory.gd`, `daynight.gd`, `food.gd`, `loot.gd`, `harvest.gd`, `forage.gd`, `seed.gd`, `chat.gd`, `settings.gd`, `perf.gd`, `raft.gd` or `zombies.gd`. `ok(name, condition)` prints PASS or FAIL, `w(seconds)` waits, `hold(action, pressed)` and `press(action)` send input (always through `parse_input_event`). The host drives the other peers through `@rpc("any_peer")` helpers at the bottom of the file. A new suite is a new `.gd` file plus an entry in `SUITES` in `run.py`.

The test scripts are quick scratch code and are not held to the game's typed-GDScript and component rules.

## Running it from a Claude cloud session

Worked in Dec 2026, when the shell can't reach the computer:

- Godot: `https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip`.
- Clone the public GitHub repo with `GIT_LFS_SKIP_SMUDGE=1`, then copy in files that are newer in the folder. LFS files can't be downloaded there: copy the `.glb` and `.fbx` files that scenes and resources refer to (about 80, the ones in `assets/**/*.tscn` too, such as `crystal.fbx`) from the folder, delete the other `.glb`, `.fbx` and `.gltf` pointers with their `.import` files, copy the `.ogg` files from the folder too (never make stand-in sounds), and replace the other pointer files with a tiny `.png`. None of these stand-ins go back to the folder. Screenshots then show shapes, not textures.
- Headless Godot keeps no `MultiMesh` transforms, so the check that a cut tree disappears from the far trees is in `seed-shots`.
- Run a suite on the unchanged code first: some checks fail now and then (todo 190). `knock` and `items` need open, flat ground around the `PlayerSpawn` in `map.tscn` (seed 0), so move the marker to such a spot when the island changes.
- One suite at a time, they share port 7799. Each takes 1 to 4 minutes, so split them over several commands.

## Not covered

- The real NodeTunnel relay: latency and packet loss (todo 73, 106). Only direct ENet is tested; `items` and `inventory` add the relay's bandwidth limits (`relay_sim.gd`).
- How anything feels in hand: camera, animation timing, sound. Rendered runs reach about 1 fps in software.
- The runner was written on Linux. On Windows, headless suites work (`zombies`, `settings`, `harvest`); the others and the rendered runs have not been tried there.
