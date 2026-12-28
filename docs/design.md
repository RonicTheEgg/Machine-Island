# Machine Island design

Version 0.44.8-dev (versioning rules in `architecture.md`).

Co-op multiplayer survival game made with Godot 4.8. The core loop is not finalized; this file records what is decided and what is open.

## Decisions
- First-person camera.
- Co-op, up to 16 players, the host sets the maximum per world. Friendly fire is a switch the host sets before pressing Play, off by default.
- Flow: main menu, lobby, loading screen, then the intro cutscene, see Menus and lobby.
- Islands are procedurally generated from one world seed. The host can type a number or any text before Play; empty is random. The same seed always gives the same island.
- Every main island has the same size and style; only the shape and what stands where change. It is about 800 m across, about 2.5 minutes on foot.
- Every island has two mountains (one about 70 m high, one about 40 m, with cliffs that are too steep to climb in places), up to three lakes to swim in, dense forests with open meadows between them, and a coast with bays and peninsulas.
- Forests can be seen from across the island as simple trees. Trees do not grow on the peaks.
- Players start on flat land near the middle of the island, picked by the seed.
- The seed is not shown during a game for now.
- The world is built when the host presses Play. Whoever joined before waits in the menu.
- Story-driven (see Story), with progression and an ending. A playthrough takes a long time, so worlds will be saved and loaded (planned, see World persistence).
- Art: Kenney asset packs plus models the user adds. Player animations are Kenney plus Mixamo.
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
- Three or more stacks of the same item that lie close together (2 m) slide into one, up to the normal stack size. Full stacks count as one of the three, so 64, 26 and 3 become 64 and 29. Two stay separate. Tools never merge.
- Tools have durability and eventually break. The starter axe is weak on purpose (50 hits). Only hits wear a tool, not swings at air.
- Holding left click keeps swinging. Empty hands and non-tool items punch. Players can swing while sprinting or jumping.
- First person should feel lively: the camera and held item bob, sway and react to landing, sprinting and swinging. Camera motion must be possible to turn off.
- Until the helicopter loot exists, every player starts with a starter axe and a starter pickaxe in the hotbar.
- Other players' heads show where they look: the head, neck and upper chest bend up and down (60 degrees at most), and when turning on the spot the head leads and the body catches up.

## Core loop (working draft, not final)
1. Gather: trees, stone, loot, meat from animals.
2. Process: bench, grinder, anvil.
3. Build and upgrade: base, fences, tool upgrades.
4. Survive: cook food, drink potions.
5. Fight: zombies, later the Cyborg.
6. Trade: crystals, then the Adventurer.
- Progression leads to the finale: map pieces, statues, the bunker, the Criminal boss fight and the ending.

## Story
- A group of adult friends (or one player alone) read online about an artifact on an island nicknamed Machine Island. Curious, they borrow a friend's helicopter and fly there. One of the players pilots it (the host).
- The Criminal shoots the helicopter down and they are stranded. Starting loot is in the back of the helicopter (starting cutscene).
- The Adventurer gives hints and sells the map pieces that lead to the statues, see Statues and the bunker.
- The 4 key parts open the Criminal's sealed underground bunker on the main island, where he is fought.
- The artifact powers his machines. After the fight the players find it next to a radio and call for rescue.
- Everyone then votes: stay on the island or go home. The run ends when the players are rescued.

## Characters
- Players: adults, with the current models.
- Criminal: main villain and final boss. Builds machines.
- Cyborg (feminine): the Criminal's machine. A tougher enemy than zombies, guards the statues.
- Zombie: enemy, part of the island itself (the Criminal didn't make them). Comes out of the ground at night, see Zombies.
- Adventurer: friendly trader. Doesn't remember who he is, breaks the fourth wall by hinting that he knows he is an NPC, and only trades and hints.

## Statues and the bunker (planned, todo 138)
- 4 map pieces, bought from the Adventurer with crystals, each lead to one statue.
- 1 statue stands on the main island and 3 on isolated islands. They are already there as decoration.
- A statue has a prompt to challenge a Cyborg swarm. Beating it gives that statue's key part. The swarm grows with the number of players, with a cap for the relay. After a loss it can be challenged again the next day.
- If everyone dies or is knocked, progress is kept: killed Cyborgs stay dead.
- The 4 key parts together make the key to the bunker.

## Day and night
- A day lasts 7 minutes and a night 3. A new day starts at sunrise.
- A game starts in the morning of day 1.
- The sun rises in the east, passes over and sets in the west. The sky turns warm around both.
- Nights are moonlit blue: the ground and shapes nearby stay visible without a light. The moon stands still in the night sky, and dark clouds pass in front of it.
- Every living thing has a faint glow at night, a soft light on the ground around it. Players have it now, zombies and others get it when they are added.
- The day number is on the HUD. The time of day only shows in the sky.
- Zombies come out of the ground at night and burrow back into it by day, see Zombies.

## Zombies
- They come out of the ground at night, a few at a time through the night, 10 to 30 m from a player, mostly from graves. Graves stand in small graveyards and alone around the island.
- How many are out at once: 3 per player on the first night, 1 more per player each night after, up to 8 per player and 32 in all. Killed ones are replaced during the night.
- Each one is different: health 90 to 140 (bigger ones have more), damage 14 to 20 per hit, and one of two looks.
- A hit makes them flinch, but it doesn't slow them down or stop an attack.
- They shamble around slowly, notice players they see within 30 m in front of them, right next to them, or hear: swinging, getting hurt and sprinting make noise. They shriek, then run at 6.5 m/s, so sprinting (8 m/s) gets away and walking (5 m/s) doesn't. One that notices someone while it climbs out of the ground finishes climbing first, then shrieks and runs.
- Their attacks can be blocked and parried like any hit; a parry staggers them.
- They pick up tools lying on the ground (not guns) and hit with the tool's damage if that is higher. They drop it when they die or burrow.
- They ignore knocked players. They chase through deep water by swimming, a bit slower than a player swims (2.5 m/s against 3, and a sprint is 5). Their attacks there are slower and do half the damage. The current pushes them back like it does players. They only go into deep water after someone; one that loses its target swims back to shore. After 30 seconds in deep water a zombie drowns, and the time runs out twice as fast on land.
- After sunrise they burrow back into the ground within a minute, but one that is chasing someone finishes the chase first.
- They have a faint glow at night, fainter than players.

## Health
- Players have 100 health. Your own is shown in a bar above the hotbar. Lost health stays white for a moment, health that comes back shows green first.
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
- A current pushes swimmers back towards the island. It starts 710 m from the middle, past the isolated islands, and is stronger than anyone can swim at 750 m. Lakes have no current.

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
- In multiplayer everyone has their own spot around the spawn point (16 spots). If someone stands on it, the next free one is used.
- Sleeping on a bedroll sets the spawn point.
- If the bedroll breaks, respawn at the default spawn point.

## Gathering
- Chop trees with an axe for wood. Small trees take 4 starter axe hits, large ones 7. Punching works too, at three times the hits. A wrong tool takes as many hits as punching and makes a dull wood knock, so it sounds different from both.
- A chopped tree falls away from the player and leaves a solid stump. 2 to 4 logs (by tree size) appear on the ground, for anyone to pick up.
- Trees do not grow back during a session.
- Mine stone deposits with a pickaxe. Nothing else damages them. 5 to 8 starter pickaxe hits and 2 to 4 stone, by size.
- Rocks come in clusters of 2 to 4: among the trees, on high ground and on steep slopes, never on the beach. They shrink with every hit, then burst, and do not grow back during a session.
- Metal comes from scrap metal, found in barrels and cardboard boxes. There is no ore.
- Kill animals for meat, see Animals. Zombies drop nothing.
- Pick wild plants, see Wild plants.
- Potions give positive effects. For now they only heal, see Survival.
- Loot cardboard boxes (meh loot) and barrels (good loot). Hold interact to open: 1 second for a box, 2 for a barrel.
- A box gives 1 to 2 items, a barrel 3 to 5: scrap metal and planks, and rarely a spare starter axe or pickaxe. The loot pops out on the ground, for anyone to pick up.
- On top of that a barrel always gives 1 to 3 crystals, and one box in four gives 1.
- Healing potions are rarer: a barrel has a small one in 25% and a large one in 10% of the cases, a box a small one in 8%.
- About 80 boxes and 30 barrels per island (half as dense as on the old, smaller island, so exploring matters), in small camps and washed up on the beach. They stay open and empty, and do not refill during a session.
- Fish come in two sizes, raw fish and large raw fish.
- Catch fish in water with a bucket (a timed click: scoop when a fish shadow is in the right spot).

## Wild plants
- Press E to pick. It goes into the inventory at once, and what doesn't fit falls to the ground.
- Berry bushes grow everywhere (about 260) and give 2 to 4 berries. Walking through one slows players and zombies to 60%.
- Mushrooms are rarer (about 90) and grow in forests.
- Carrots, beets and wheat grow in patches of 4 to 9, about 10 patches each. Wheat is only in meadows.
- Apple trees (about 30) stand in meadows and give 2 to 4 apples. They can't be chopped for now.
- Bamboo is rare and grows on beaches, a few clumps at a time. It is a resource for later recipes.
- Bushes, mushrooms and apple trees are ripe again after 2 days. Carrots, beets, wheat and bamboo are gone for good, so farming has a purpose.
- Every plant has its own seed item, which sometimes comes on top (15 to 35%). Seeds have no use until farming.
- Bushes and apple trees have the same green as the other trees. Bamboo, wheat and apple trees sway in the wind like them. There are no flowers.
- Raw: berries 5 hunger, carrots and beets 10, apples 12, mushrooms 4. They don't hurt. Wheat can't be eaten.

## Mushrooms and effects
- Every mushroom is a "??? Mushroom". Its type is random and nobody can see it. It is decided when it is eaten, brewed or identified.
- An item that identifies mushrooms comes later, traded by the Adventurer (todo 178). Brewing gives the full effect (todo 173).
- Eaten raw it has a weak effect: healing (8 health in 8 s), poison (10 health in 10 s), speed (15% for 30 s), stamina (sprinting costs 35% less for 30 s) or luck (1 minute).
- Poison can knock or kill. Being knocked or dying ends all effects.
- Luck makes the rare things in boxes and barrels, and seeds, more likely.
- The player sees what it feels and how long it lasts, above the health bar.

## Processing
- Basic recipes are known from the start, the rest need blueprints.
- Construction bench: general items and buildings.
- Grinder: refining resources.
- Anvil: making and upgrading tools.

## Building
- Walls, beds, tents, and chests (chests store items).
- Bedroll is the respawn point. Sleeping skips the night when most players sleep.
- Use a hammer to build. Pieces snap to a grid.
- Zombies can damage buildings at night.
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
- Raw food gives less and takes 5 health, but never the last one. Raw meat 15, raw fish 10, large raw fish 20.
- Cooked meat gives 40 hunger and 5 health.
- Healing potions: small 20 health, large 80, spread over 5 seconds. Taking damage does not stop it, being knocked or dying does. Drinking another one adds up.
- Drinking works like eating (hold right click, 1.5 seconds), only below full health. Potions give no hunger and only work on yourself, never on a knocked teammate. They stack to 16 (small) and 8 (large).

## Campfire
- B shows where it would go (B again: the next thing to build), left click places it, right click cancels. It costs 4 stone and 2 logs, until the building system takes over.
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
- Pistol, revolver, shotgun and flare gun, with the models in `assets/models/world/props`. No rifle, sniper, grenade, flashbang or silencers.
- The model variants are tiers: one is stronger than another (2 pistols, 3 revolvers, 2 shotguns).
- The flare gun signals friends, lights up an area, scares or burns zombies and is part of the rescue ending.
- Ammo can be both crafted and found as loot.

## Weapons before guns, and repair (planned, todo 165 and 36)
- A knife. Tools work as weapons too.
- Worn tools and weapons are repaired at the anvil.
- Healing items (potions) come from loot and brewing.

## Light (planned, todo 166)
- A wooden torch is lit at a campfire and runs out.
- A flashlight runs on batteries. Batteries come from loot, the Adventurer and crafting.

## Raft
- B places it on the water, at least 0.6 m deep. B goes from the campfire to the raft, then closes. It costs 8 logs and 8 bamboo. This is temporary: the building system (todo 37) takes it over.
- Up to 4 players, each on a fixed spot. E boards and leaves. Riders look around, but don't walk on it.
- Everyone steers: W and S push, A and D turn. All keys add up, and opposite ones cancel out.
- One paddle per player, in the hand. More paddles make it faster: 3.1 m/s with one, 6.2 with four. Bare hands paddle too, slowly.
- Paddles will be made at the construction bench (todo 35). Until then they only come from `/give`.
- Paddling costs no stamina, and stamina comes back on board.
- A rider with a paddle in the hand sits and paddles with both hands (`paddling.fbx`, from the user).
- On board players can swing, block, eat and drink. They can't pick up, loot, build, revive or carry.
- Knocked and dead riders fall off next to the raft. A knocked player can't be taken along.
- Swimming zombies hit whoever is on board, not the raft. Tools and fists break it (120 health, half the materials drop), but nobody hits the raft they are on.
- It stops at the shore and at rocks, and the current far out pushes it back. An empty raft stays where it is.

## Objectives and the boss fight (planned, todo 168 and 43)
- A journal screen and a small HUD tracker show map pieces, key parts and the next goal.
- The boss fight is waves of Cyborgs first, then the Criminal.

## World persistence (planned, todo 135)
- Worlds are saved and loaded, because the game has an ending but takes long to play through.
- Several named worlds.
- The host's world saves at each sunrise, every 5 minutes, on quit and with a save button.
- Clients get a copy of the world when they leave, and can host it themselves.
- Players are recognized when they rejoin and get back their items, position, health, hunger, and the knocked or dead state.
- Someone who leaves while knocked or dying keeps the items, also with keep inventory off.
- Until then a player who leaves loses everything they carry.

## Isolated islands
- 3 to 6 small islands around the main one, 50 to 120 m across. The number, sizes and places are random per seed.
- Players swim there, barely: the swim is about 80 to 95 m, nearly a whole stamina bar. A raft is the safe way. They are visible from the main island, and the distance fog must not cover them.
- Small ones have one rare chest, large ones two. Hold 3 seconds to open. It has 8 to 15 crystals and 1 or 2 large healing potions, later also gun blueprints (todo 113). It opens once, and the loot is for anyone.
- They have trees, rocks, wild plants, and some of the boxes and barrels.
- Each has a few graves, and zombies come at night like on the main island.
- The three largest have a statue.
- The current only pushes back swimmers who leave the map.

## Upgrades
- Upgrade tools at the anvil.
- Fortify with metal panels.

## Economy
- The currency is crystals. They buy the Adventurer's map pieces.
- A crystal is a normal item: it takes an inventory slot (stacks to 64), can be dropped and given to others, and is picked up with interact.
- They come from barrels and boxes. When a player dies they follow the keep inventory rule like everything else.
- They glow softly, so they are easy to find in the grass at night.
- The Adventurer also sells batteries and ammo, seeds, blueprints, food and potions, and the mushroom identifiers.
- The stay or leave vote: the host decides a tie. Players who stay play freely and can radio to leave at any time.

## Menus and lobby (planned, todo 141 to 145)
- Main menu: Play, Settings, Credits, Quit, over a slow live flyover of the island.
- Play shows every saved world, a Create New World button, joining by room code and a public server list.
- A world is single player or multiplayer, and can be toggled. Toggling to solo keeps the other players' characters for later.
- A new world opens a lobby: players at a campfire at night (no day cycle), characters on the left, buttons on the right. Anyone can change their skin.
- The host sets the seed, the max players (up to 16), difficulty (Easy, Normal, Hard), friendly fire and keep inventory, and can kick or ban.
- All random generation follows the one seed: terrain, islands, trees, rocks, boxes, barrels and so on.
- Start shows the loading screen (progress bar, gameplay tips, helicopter animation) while everyone generates the island. Once all have loaded, the helicopter cutscene plays. Players can vote to skip it.
- Opening an existing multiplayer world goes to the lobby first, without the cutscene. A solo world goes straight to loading.
- Players can join anytime after the start. New players pick a skin first.

## Names, chat and commands
- Every player types a name (16 characters at most) and picks one of 10 colors in the main menu. An empty name becomes Player 1, 2 and so on. A name that is taken gets a number, like Sam (2).
- Name tags float above other players in their color, within about 25 m and through walls. The tag is red while the player is knocked and hidden while dead. You never see your own.
- A list of everyone is always in the top right corner in multiplayer, with a label for the host and operators.
- `/` opens an empty chat, Enter sends, Escape closes. The player can't move or act while typing. Lines fade after 8 seconds and come back while the chat is open.
- What a player says also pops up in a speech bubble above its head and fades. A new message, and later an emote, replaces the old one. You never see your own.
- The chat says who joined, left, was knocked down, died, was kicked or was banned.
- Commands begin with `/` in the chat, so `/` twice. The host and the players it promotes with `/op` can use them, except `/god`, which is the host's; everyone has `/help` and `/list`. Only the host can promote, and operators can't throw out each other or the host.
- `/kick`, `/ban`, `/unban`, `/op`, `/deop`, `/time`, `/day`, `/friendlyfire`, `/keepinventory`, `/give`, `/heal`, `/tp`, `/kill`, `/god`, `/fling`, `/spawn zombie`, `/killall zombies`. They work in singleplayer too, except the first five.
- `/god [player]` turns god mode on or off: flying (jump up, crouch down, sprint faster) without passing through things, no damage or drowning, no hunger or stamina drain, and zombies don't notice. Turning it off high up doesn't hurt.
- Bans and operators last until the room closes. A ban follows the game install, not the name.
- A flung player takes normal fall damage when it lands, unless god mode is on, which can't be flung.

## Weather and blood moon (planned, todo 146 and 147)
- Rain: zombies hear less, visibility is lower, and open fires burn out faster.
- Blood moon: a rare night with stronger zombies. One follows each statue, and they rarely happen at random.

## Navigation and hints (planned, todo 148 and 149)
- A compass. Middle click places a marker that everyone sees on it.
- Popup hints teach new players.

## Farming and brewing (planned, todo 172 and 173)
- Farming: till soil, plant seeds and water the crops. Rain waters them.
- Without rain, crops are watered with the bucket, filled at a lake. It is the fishing bucket.
- Growth time differs per crop.
- Crops die without water, and animals eat them.
- Brewing uses mushrooms (see Mushrooms and effects) and makes healing potions, buff potions, and poisons or throwables.
- More cooking comes later (todo 174).

## Atmosphere and UI (planned, todo 67, 150 and 175)
- Fireflies and ambient particles such as falling leaves.
- Ambient noises on the island.
- The UI is reworked with the pack in `assets/models/ui/interface`, before any new screen is built.

## Local couch co-op (planned, todo 69 and 70)
- Split screen for up to 4 players, offline only.
- Keyboard and mouse plus controllers.
- Built early: controller support and split screen come before new screens, so every new screen works with both.

## Audio (planned, todo 150)
- Island ambience, menu music and boss music. Files come from the user.

## Settings (planned, todo 59)
- Graphics presets, volume sliders, key rebinding, sensitivity, FOV and accessibility options.

## Ending, social and extras (planned)
- Leaving the island shows a rescue cutscene, run stats (days, kills, deaths) and credits.
- Emotes.
- Backpacks, armor, traps and base defenses.

## Zombies in water (planned, todo 126)
- Zombies make a splash and ripple when they enter the water.

## Animals (planned, todo 157)
- Meat comes from animals. All of them drop the same raw meat. Zombies drop nothing.
- From the user's animal asset pack: bull, cow, deer, stag, fox, wolf, donkey, horse, white horse and husky.
- Some fight back. The bull is neutral unless attacked. Wolves are sometimes hostile and can't be tamed. A husky attacks if provoked.
- Donkeys, horses and huskies are tamed by feeding them. Donkeys and horses can be ridden. The white horse is faster than the donkey but harder to tame.
- A tamed husky follows or stays, attacks your target, warns of zombies and carries a small bag.
- Horses eat apples and wheat, donkeys eat wheat. Huskies only eat meat; now and then they hunt other animals, and killing zombies feeds them too.
- Tamed animals don't die: they are knocked and can be revived.
- Killed animals slowly respawn, so meat never runs out.
- Bigger animals drop more meat (for example fox 1, deer 3, cow or bull 5).
- In multiplayer anyone can ride or command a tamed animal.
- The husky bag takes any item and has a few slots.
- Foxes are fast and now and then steal any item from a player's chest. A fox drops it if hit or killed. Once no player can see it, it burrows into the ground and the item is gone.
- Zombies don't go after animals, but attack back when a tamed husky attacks them.

## Open questions
- Animals: the meat amount for each, and how many slots the husky bag has.
- Core loop and progression structure.
- Currency: prices.
- Cyborg swarms: the size per player and the cap.
- Guns: recipes, damage and how much stronger each tier is.
- Torch burn time, flashlight battery life, and what a paddle costs.
- Fishing: the timing and how often fish shadows appear.
- Brewing: the recipes, the buffs, and what the poisons and throwables do.
- Farming: the growth time of each crop.
- Cooking: the recipes.
- The 16 player maximum is not measured over the relay, which caps traffic to each peer at 64 KiB/s; the host receives every client's sync. See `architecture.md`, NodeTunnel transport and relay limits.
- Blood moon: how much stronger zombies get, and how rare the random ones are.
- Backpacks, armor and traps: designed when it is their turn.

