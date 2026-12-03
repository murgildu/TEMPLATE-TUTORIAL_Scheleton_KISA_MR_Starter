extends XRToolsPickable
## A creature that wanders about on whatever it stands on, and can be picked up.
##
## It is an XR Tools pickable, so hands and controllers grab it like the ball.
## Left alone on a surface it walks, turns away from walls and from edges, and
## stops for a moment now and then. Put it on a table and it stays on the
## table; put it on the floor and it walks around the furniture.
##
## Its senses are three RayCast3D children, set up in the scene:
## [br]- GroundRay points down from its middle: is it standing on something?
## [br]- FrontRay points ahead: is something in the way?
## [br]- EdgeRay points down a step ahead: does the ground go on?
## [br]Which physics layers they see decides what counts as ground and wall.

## Walking speed in metres a second. It should match the walk animation, or
## the feet slide.
@export var walk_speed: float = 0.14

## Fastest turn, in radians a second.
@export var turn_speed: float = 3.0

## Shortest and longest stretch of walking before a stop, in seconds.
@export var walk_seconds: Vector2 = Vector2(3.0, 8.0)

## Shortest and longest stop, in seconds.
@export var rest_seconds: Vector2 = Vector2(1.0, 3.0)

@export_group("Animations")

## Names of the model's animations for each state.
@export var walk_animation: StringName = &"Walk"
@export var rest_animation: StringName = &"Idle"
@export var held_animation: StringName = &"PickedUp"

@onready var _ground_ray: RayCast3D = $GroundRay
@onready var _front_ray: RayCast3D = $FrontRay
@onready var _edge_ray: RayCast3D = $EdgeRay
@onready var _animations: AnimationPlayer = $Model/AnimationPlayer

# The direction it wants to face, as a turn around the vertical axis.
var _heading: float = 0.0
var _walking: bool = false
var _time_left: float = 0.0


func _ready() -> void:
	super()
	picked_up.connect(_on_picked_up)
	dropped.connect(_on_dropped)

	# The clips of the model play once unless told to loop.
	for clip in [walk_animation, rest_animation, held_animation]:
		_animations.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

	_heading = global_rotation.y
	_time_left = randf_range(rest_seconds.x, rest_seconds.y)


func _physics_process(delta: float) -> void:
	# In a hand or in the air there is nothing to walk on. In the air and
	# frozen means the start area is holding it up until someone takes it.
	if is_picked_up():
		_animations.play(held_animation, 0.2)
		return
	if not _ground_ray.is_colliding():
		_animations.play(rest_animation if freeze else held_animation, 0.2)
		return

	# Standing on something, and nothing holds it: let physics have it. The
	# start area leaves bodies frozen until they are touched.
	if freeze:
		freeze = false

	_time_left -= delta
	if _time_left <= 0.0:
		_walking = not _walking
		if _walking:
			_heading = randf_range(-PI, PI)
			_time_left = randf_range(walk_seconds.x, walk_seconds.y)
		else:
			_time_left = randf_range(rest_seconds.x, rest_seconds.y)

	# Turn towards the heading. Walk only once it roughly faces that way.
	var turn_left := angle_difference(global_rotation.y, _heading)
	var facing := absf(turn_left) < 0.4
	if _walking and facing and _is_blocked():
		# Roughly back the way it came.
		_heading = wrapf(global_rotation.y + PI + randf_range(-1.0, 1.0), -PI, PI)
		facing = false

	angular_velocity = Vector3(0.0, clampf(turn_left * 6.0, -turn_speed, turn_speed), 0.0)

	# Its own speed along the ground; falling is left to gravity.
	var speed := walk_speed if _walking and facing else 0.0
	var forward := -global_basis.z
	linear_velocity = Vector3(forward.x * speed, linear_velocity.y, forward.z * speed)

	_animations.play(walk_animation if _walking else rest_animation, 0.2)


func _is_blocked() -> bool:
	if _front_ray.is_colliding():
		Log.debug("wanderer", "%s turns away from %s" % [name, _front_ray.get_collider().name])
		return true
	if not _edge_ray.is_colliding():
		Log.debug("wanderer", "%s turns away from an edge" % name)
		return true
	return false


# On its own it can only turn around the vertical axis, so it cannot fall
# over. In a hand it has to follow the hand whichever way that turns.
func _on_picked_up(_pickable: Node3D) -> void:
	axis_lock_angular_x = false
	axis_lock_angular_z = false


# However it was held, it lands on its feet.
func _on_dropped(_pickable: Node3D) -> void:
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	global_basis = Basis(Vector3.UP, global_rotation.y)
	angular_velocity = Vector3.ZERO
	_walking = false
	_time_left = randf_range(rest_seconds.x, rest_seconds.y)
