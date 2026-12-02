extends Area3D
class_name ApexJumpPad

## Apex-style Jump Pad:
## - Walking/sprinting onto pad launches high & forward
## - Sliding onto pad launches flatter & faster (classic Apex slide-pad!)
## - Opens a generous lurch window for midair tap-strafing

@export var normal_up_speed: float = 13.5
@export var normal_forward_speed: float = 11.5
@export var slide_up_speed: float = 9.5
@export var slide_forward_speed: float = 15.5
@export var lurch_window_bonus: float = 0.65


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not (body is ApexPlayer):
		return
	var player := body as ApexPlayer

	var horiz_vel := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var launch_dir := horiz_vel.normalized() if horiz_vel.length() > 0.5 else -player.global_transform.basis.z

	var sliding := player.move_type == ApexPlayer.MoveType.SLIDE
	var up_spd := slide_up_speed if sliding else normal_up_speed
	var fwd_spd := slide_forward_speed if sliding else normal_forward_speed

	var launch_vel := launch_dir * maxf(fwd_spd, horiz_vel.length()) + Vector3(0.0, up_spd, 0.0)
	player.launch(launch_vel, lurch_window_bonus, true)
