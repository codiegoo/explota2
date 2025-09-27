extends Area2D
## Explosivo simple:
## - Está en el grupo "explosive" (para que las balas lo detecten).
## - Si recibe apply_hit(), explota y se destruye.
## - Si nadie lo “usa”, desaparece tras despawn_time.

@export var explosion_scene: PackedScene        # arrastra aquí tu Explosion.tscn
@export var despawn_time: float = 12.0          # desaparece si nadie lo usa en Xs

@onready var _despawn_timer: Timer = Timer.new()

func _ready() -> void:
	add_to_group("explosive")
	# Timer de autodespawn
	_despawn_timer.wait_time = despawn_time
	_despawn_timer.one_shot = true
	add_child(_despawn_timer)
	_despawn_timer.timeout.connect(_on_despawn_timeout)
	_despawn_timer.start()

func apply_hit() -> void:
	_explode()

func _explode() -> void:
	if explosion_scene:
		var e: Node2D = explosion_scene.instantiate()
		e.global_position = global_position
		get_tree().current_scene.add_child(e)
	queue_free()

func _on_despawn_timeout() -> void:
	queue_free()
	
	
	
	
	
