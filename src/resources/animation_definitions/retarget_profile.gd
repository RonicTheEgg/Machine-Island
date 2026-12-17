class_name RetargetProfile extends Resource
## The target skeleton of MixamoImport (bone names, parents and rest pose), which
## Mixamo bone drives which target bone, and the clips to cut out of each file.
## Data only. The rest pose is copied from the target model, because an import
## script can't rely on another asset being imported first.

## Path from the AnimationPlayer's root node to the target Skeleton3D.
@export var skeleton_path: String = "Root/Skeleton3D"
@export var bone_names: PackedStringArray = PackedStringArray()
@export var bone_parents: PackedInt32Array = PackedInt32Array()
@export var bone_rests: Array[Transform3D] = []
## Target bone that gets the position of the hips (the skeleton's root).
@export var root_bone: StringName = &"HipsCtrl"
## Target bone name to Mixamo bone name (without the "mixamorig_" prefix).
@export var bone_map: Dictionary[StringName, StringName] = {}
## Frames per second the clips are sampled at.
@export var fps: float = 30.0
@export var clips: Array[RetargetClip] = []

