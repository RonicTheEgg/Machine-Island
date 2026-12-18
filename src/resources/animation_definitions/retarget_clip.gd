class_name RetargetClip extends Resource
## One animation cut out of a Mixamo file and put onto another skeleton by
## MixamoImport. Data only.

enum Centering {
	## Keeps the hips where the clip has them.
	NONE,
	## Slides the hips over the clip so they end above the origin.
	TO_END,
	## Starts with the hips above the origin and slides back to the clip's own path.
	FROM_START,
	## Moves the whole clip so the hips of its last frame are above the origin.
	ALL,
	## Takes out the steady movement of a looping clip that was not downloaded
	## In Place, so the hips start and end above the origin.
	IN_PLACE,
}

## File name of the Mixamo file, for example "revive.fbx".
@export var source_file: String = ""
## Name of the animation in the imported library.
@export var name: StringName = &""
@export var start_frame: int = 0
## Last frame, included. -1 is the last frame of the file.
@export var end_frame: int = -1
@export var loop_mode: Animation.LoopMode = Animation.LOOP_NONE
## Turns the clip around the vertical axis, in degrees.
@export_range(-180.0, 180.0, 1.0, "suffix:°") var turn: float = 0.0
## Moves the hips sideways over the clip, so a body lying down ends up above the
## player's position instead of where the animation dropped it.
@export var centering: Centering = Centering.NONE
## For a clip that only plays over the upper body, with the legs of another clip.
## The hips stay at rest and the spine takes over their turn, so the chest and
## arms keep the direction they have in the clip.
@export var upper_body: bool = false
## Moves the whole body up or down, in metres.
@export var height: float = 0.0
