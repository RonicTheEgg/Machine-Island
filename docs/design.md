# Machine Island design

Version 0.35.0-dev (versioning rules in `architecture.md`).

Co-op multiplayer survival game made with Godot 4.8. The core loop is not finalized; this file records what is decided and what is open.

## Decisions
- First-person camera.
- Co-op, no player limit per world. Friendly fire is a switch the host sets before pressing Play, off by default.
- Flow: players join a lobby, the host starts the game, then an intro cutscene plays (story context, and it can mask loading).
- Islands are procedurally generated.
- Story-driven, with progression and an ending. A playthrough takes a long time, so worlds will be saved and loaded (planned, see World persistence).
- Art: Kenney asset packs. Player animations are Kenney plus Mixamo. No other custom assets.
- Guns are confirmed, see Guns.
- Inventory: 9 hotbar slots (keys 1-9) and 27 main slots.
- While the inventory is open, a line under it shows what a right click (take half, take, place one or drop one) and Q (drop one, hold for more) do at the mouse.
- With a stack on the cursor, clicking outside the inventory drops it: left click the whole stack, right click one item.
- Q drops one item: from the stack on the cursor, else from the slot under the mouse, else from the hand. After 0.5 seconds of holding it keeps dropping, 10 items a second, also with the inventory closed. It stops with the stack or when the mouse moves to another slot, so it never empties the next one.
- Holding right click with a stack on the cursor puts one item in each slot the mouse passes over, once per drag. Double left click on an item takes all of that item from the whole inventory, hotbar included, into the held stack, up to the stack size.
- Items react at once for the player who uses them. If the host refuses something, it silently goes back.
- Items dropped in the sea float.
- Players and zombies push dropped items out of their way when they walk into them.
- A dropped stack shows its item count above it. Single items show nothing.
- Three or more stacks of the same item that lie close together (2 m) slide into one, up to the normal stack size. Two stay separate. Tools never merge.
- Tools have durability and eventually break. The starter axe is weak on purpose (50 hits). Only hits wear a tool, not swings at air.
- Holding left click keeps swinging. Empty hands and non-tool items punch. Players can swing while sprinting or jumping.
- First person should feel lively: the camera and held item bob, sway and react to landing, sprinting and swinging. Camera motion must be possible to turn off.
- Until the helicopter loot exists, every player starts with a starter axe and a starter pickaxe in the hotbar.
- Other players' heads show where they look: the head, neck and upper chest bend up and down (60 degrees at most), and when turning on the spot the head leads and the body catches up.

## Core loop (working draft, not final)
1. Gather: trees, stone, loot, zombie meat.
2. Process: bench, grinder, anvil.
3. Build and upgrade: base, fences, tool upgrades.
4. Survive: cook food, drink potions.
5. Fight: zombies, later the Cyborg.
6. Trade: currency, then the Adventurer.
- Progression leads to the finale: the Criminal boss fight and the ending.

## Story (not final)
- Players are on a helicopter tour. The Criminal shoots the helicopter down.
- Starting loot is in the back of the helicopter (starting cutscene).
- The Criminal is the final boss, killed in a boss fight in the finale.

## Characters
- Criminal: main villain and final boss.
- Cyborg (feminine): the Criminal's spawn. A tougher enemy than zombies.
- Zombie: enemy. Comes out of the ground at night, see Zombies.
- Adventurer: friendly trader.

## Day and night
- A day lasts 10 minutes and a night 5. A new day starts at sunrise.
- A game starts in the morning of day 1.
- The sun rises in the east, passes over and sets in the west. The sky turns warm around both.
- Nights are moonlit blue: the ground and shapes nearby stay visible without a light. The moon stands still in the night sky, and dark clouds pass in front of it.
- Every living thing has a faint glow at night, a soft light on the ground around it. Players have it now, zombies and others get it when they are added.
- The day number is on the HUD. The time of day only shows in the sky.
- Zombies come out of the ground at night and burrow back into it by day, see Zombies.

## Zombies
- They come out of the ground at night, a few at a time through the night, 10 to 30 m from a player, mostly from graves. Graves stand in small graveyards and alone around the island.
- How many are out at once: 6 per player on the first night, 3 more per player each night after, up to 15 per player and 60 in all. Killed ones are replaced during the night.
- Each one is different: health 75 to 120 (bigger ones have more), damage 12 to 18 per hit, and one of two looks.
- A hit makes them flinch, but it doesn't slow them down or stop an attack.
- They shamble around slowly, notice players they see within 30 m in front of them, right next to them, or hear: swinging, getting hurt and sprinting make noise. They shriek, then run at 6.5 m/s, so sprinting (8 m/s) gets away and walking (5 m/s) doesn't.
- Their attacks can be blocked and parried like any hit; a parry staggers them.
- They pick up tools lying on the ground (not guns) and hit with the tool's damage if that is higher. They drop it when they die or burrow.
- They ignore knocked players. They chase through deep water by swimming, a bit slower than a player swims (2.5 m/s against 3, and a sprint is 5). Their attacks there are slower and do half the damage. The current pushes them back like it does players. They only go into deep water after someone; one that loses its target swims back to shore. After 30 seconds in deep water a zombie drowns, and the time runs out twice as fast on land.
- After sunrise they burrow back into the ground within a minute, but one that is chasing someone finishes the chase first.
- They have a faint glow at night, fainter than players.

## Health
- Players have 100 health. Your own is shown in a bar above the hotbar.
- Falling hurts from about 6 m and kills from about 25 m. Normal jumps are free.
- A hit takes 5 health with bare hands, 15 with the starter pickaxe and 20 with the starter axe. Hitting a player wears the tool.
- After 8 seconds without damage, 1 health comes back every 3 seconds, but only up to half. The rest needs food or potions.
- A player who gets hit flinches for the others to see and gets a jolt of the camera; a big hit (a fifth of the health or more) plays a bigger flinch. The flinch doesn't stop a swing or a block.

## Stamina
- Players have 100 stamina, shown in a small bar under the reticle. The bar hides while it is full.
- Sprinting drains it: a full bar lasts 10 seconds (about 80 m). Walking, jumping, swinging and punching are free, and so is holding sprint while standing still.
- After 1 second without sprinting it refills, in 5 seconds from empty.
- At 0 the player can only walk until 20% is back (about 2 seconds).
- Carrying a knocked player changes nothing.
- It keeps refilling while knocked, and respawning fills it up.
- Blocking and parrying use it too, see below.

## Blocking and parrying
- Right click. The first 0.4 seconds parry, holding on blocks. A quick tap only tries to parry.
- The guard covers the front (70 degrees to each side). Hits from behind go through.
- Block with a tool: no damage, and it takes as much stamina as the hit would have done damage. The tool wears by one hit.
- Block with bare hands or a resource: 1.5 times the stamina, and 30% of the damage gets through.
- Parry, the same with anything in hand: no damage, gives 15 stamina, and the next hit within 2 seconds does 1.5 times the damage. It staggers enemies, not players.
- A tap that parries nothing costs 10 stamina. After a try it takes half a second until the next one can parry; blocking works meanwhile.
- When a block takes the last stamina, the guard breaks: no blocking or swinging for 1 second.
- Walking works normally with the guard up. Holding sprint walks faster (6.2 m/s instead of 5) and drains 4 stamina per second instead of 10.
- The right click prompt (hold to block, tap to parry) shows under the reticle while a standing player is in reach, later enemies too.
- No blocking while swimming, carrying, reviving or knocked. On a knocked player the right click carries.

## Swimming
- In deep water players float at the surface. There is no diving. While the camera is under water (after a fall), the screen turns blue.
- Swimming is 3 m/s, sprinting 5 m/s.
- Deep water drains stamina all the time, also while floating: a full bar lasts 30 seconds. Sprinting drains it 1.3 times as fast. It refills on land only.
- At 0 stamina the player loses 5 health per second. Drowning kills at once, without the knocked state. The body floats, and so do its items.
- Swimmers can pick up and loot, but not swing or hold their item.
- Falling into deep water never hurts.
- A knocked player floats and keeps bleeding, but doesn't drown. Others can tow them at normal swim speed; reviving needs solid ground under the helper.
- A current pushes swimmers back towards the island. It starts 200 m from the middle and is stronger than anyone can swim at 250 m.

## Knocked state
- Multiplayer only. At 0 health a player is knocked instead of dying. In singleplayer the player just dies.
- Hostiles ignore knocked players (once there are hostiles).
- Being knocked switches to a third-person view; the mouse turns the camera. The player falls and lies on the ground, and crawls slowly (1 m/s) where the camera looks. Lying and crawling roll into each other.
- The bleed bar is a second health bar, in the health bar's place: 100 points that drain to 0 in 1 minute. Hits while knocked come off it.
- Holding E for 3 seconds gives up and bleeds out at once.
- Other players revive by holding E on the knocked player. It takes 10 seconds, the reviver kneels, and it gives 20 health. Letting go, moving or looking away stops it, and the progress resets. The bleeding pauses during a revive only.
- Right click on a knocked player picks them up; right click again puts them down in front. The carrier moves at normal speed but can't swing, use items, loot or pick things up. The carrier's own view leaves out the carried body, so it doesn't block the view.
- A carried player can look around, hold E to give up, or press Space to break free.
- After bleeding out, a player dies (the body rolls onto its back and goes limp) and respawns. Their items drop, unless dropping is turned off.
- There is no losing the run, also when every player is knocked. The last player standing who gets knocked waits the minute like everyone else.

## Death and respawn
- The body falls down and the camera pulls out into a drone shot that circles it. After 3 seconds a menu with a Respawn button fades in on top. The same in singleplayer and multiplayer.
- All items scatter around the body by default, for anyone to pick up. The host can switch on keep inventory before pressing Play.
- Respawning gives full health.
- Sleeping on a bedroll sets the spawn point.
- If the bedroll breaks, respawn at the default spawn point.

## Gathering
- Chop trees with an axe for wood. Small trees take 4 starter axe hits, large ones 7. Punching works too, at three times the hits.
- A chopped tree falls away from the player and leaves a solid stump. 2 to 4 logs (by tree size) appear on the ground, for anyone to pick up.
- Trees do not grow back during a session.
- Mine stone deposits with a pickaxe. Nothing else damages them. 5 to 8 starter pickaxe hits and 2 to 4 stone, by size.
- Rocks come in clusters of 2 to 4: among the trees, on high ground and on steep slopes, never on the beach. They shrink with every hit, then burst, and do not grow back during a session.
- Metal comes from scrap metal, found in barrels and cardboard boxes. There is no ore.
- Kill zombies for meat: 1, or 2 from a big one.
- Potions give positive effects. For now they only heal.
- Loot cardboard boxes (meh loot) and barrels (good loot). Hold interact to open: 1 second for a box, 2 for a barrel.
- A box gives 1 to 2 items, a barrel 3 to 5: scrap metal and planks, and rarely a spare starter axe or pickaxe. The loot pops out on the ground, for anyone to pick up.
- About 40 boxes and 15 barrels per island, in small camps and washed up on the beach. They stay open and empty, and do not refill during a session.
- Fish come in two sizes, raw fish and large raw fish.
- Catch fish in water with a bucket (minigame idea, not designed).

## Processing
- Construction bench: general items and buildings.
- Grinder: refining resources.
- Anvil: making and upgrading tools.

## Building
- Walls, beds, tents, and chests (chests store items).
- Bedroll is the respawn point.
- Use a hammer to build.
- Building system:
  - The outside of a base is fences.
  - Frames are wood or metal.
  - A canvas roof (`structure-canvas`) is a building piece, not a resource.
  - Planks for walls.
  - Metal panels go over planks.
  - Other metal components replace the doorway, roof, and wall.

## Survival
- Hunger is a second bar next to the health. A full one (100) lasts 15 minutes, and goes down twice as fast while sprinting. It stands still while knocked.
- Below 25 health doesn't come back by itself. At 0 the player loses 2 health every 4 seconds, down to 10. Hunger alone never kills.
- A respawn fills it up.
- Hold right click with food in hand to eat, 1.5 seconds. Food can't block.
- Raw food gives less and takes 5 health, but never the last one. Zombie meat 15, raw fish 10, large raw fish 20.
- Cooked meat gives 40 hunger and 15 health.

## Campfire
- B shows where it would go, left click places it, right click cancels. It costs 4 stone and 2 logs, until the building system takes over.
- It needs open, fairly flat ground away from the water.
- It burns for 2 minutes. Every log adds 2 minutes, up to 10. A fire that went out can be lit again with a log.
- Holding E with logs in hand builds a stand over it (3 logs). Food hangs on the stand, up to 6 pieces, and cooks in 30 seconds while the fire burns. It never burns.
- Anyone can take the food off.
- Fish needs its own stand (`campfire-fishing-stand`), later with fishing or building. Until then fish can only be eaten raw.
- Hitting it breaks it: half the materials and all the food drop.
- At night it lights up the area, and zombies wandering within 40 m come to look. It hurts nobody.

## Guns (planned, todo 113 and 114)
- Guns are made at the anvil. They are never found as loot.
- Each gun has its own blueprint, and blueprints are rare. They are super rare in barrels, and a bit more common in the rare chests on isolated islands.
- More details when guns are built.

## World persistence (planned, todo 135)
- Worlds are saved and loaded, because the game has an ending but takes long to play through.
- Players are recognized when they rejoin and get back their items, position, health, hunger, and the knocked or dead state.
- Someone who leaves while knocked or dying keeps the items, also with keep inventory off.
- Until then a player who leaves loses everything they carry.

## Isolated islands (planned, todo 112)
- Small islands away from the main one, with chests that hold rare loot, blueprints among it.

## Upgrades
- Upgrade tools at the anvil.
- Fortify with metal panels.

## Economy
- Currency is undecided.
- The Adventurer has items to trade.
- Currency could be earned from killing zombies or from barrel and box loot.

## Open questions
- Whether sleeping skips the night.
- Core loop and progression structure.
- World saving: when it saves, how many worlds, and whether clients can host a copy.
- Currency details.
- Fishing minigame design.
- Guns: which ones, ammo, recipes.
- Isolated islands: how players get there.
- Zombies swim after players now, so the water is no longer a way out. The current pushes swimmers back from 200 m out, and the map ends at 256 m. Should they get a splash sound and a ripple when they enter the water?
- Other potion effects beyond healing.
- What the Cyborg does in the story, and when the Criminal spawns it.
- Practical player limit: "no player limit" is bounded by the relay, which caps traffic to each peer at 64 KiB/s, and the host receives every client's sync. Not measured yet; see `architecture.md`, NodeTunnel transport and relay limits.
