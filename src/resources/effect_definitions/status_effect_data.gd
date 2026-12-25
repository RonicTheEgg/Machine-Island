class_name StatusEffectData extends Resource
## Something that works on a player for a while, like after a mushroom or a potion.
## Data only; StatusEffectComponent runs it.

enum Kind {
	## strength is the health it gives over its whole duration.
	HEALING,
	## strength is the health it takes over its whole duration. It can kill.
	POISON,
	## strength is added to the speed on land: 0.15 is 15% faster.
	SPEED,
	## strength is the part of the stamina that sprinting no longer costs.
	STAMINA,
	## strength makes the rare things in containers and plants more likely.
	LUCK,
}

@export var kind: Kind = Kind.HEALING
## Shown to the player while it lasts.
@export var message: String = "You feel better"
@export var color: Color = Color.WHITE
@export_range(0.0, 100.0, 0.01) var strength: float = 10.0
@export_range(1.0, 600.0, 1.0, "suffix:s") var duration: float = 10.0
