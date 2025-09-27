extends CharacterBody2D

# ====== Constantes ======
const MOVE_SPEED: float = 300.0
const BULLET_TRAIL_TIME: float = 0.08       # segundos
const BULLET_TRAIL_COLOR := "#e2b822"       # html color

# ====== Nodos ======
@onready var raycast: RayCast2D = $RayCast2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var bullet_spawn_point: Node2D = $BulletSpawnPoint
@onready var bullet_trail_timer: Timer = $BulletTrailTimer

# ====== Estado ======
@export var input_prefix: StringName = ""   # "" = genérico (WASD + Mouse/Arrows). Usa "p1","p2"... si quieres sets con prefijo.
var anim: String = "idle"
var _trail: Line2D = null
var screen_size: Vector2 = Vector2.ZERO
var _last_aim_dir: Vector2 = Vector2.RIGHT

func _ready() -> void:
	_setup_inputs()  # asegura WASD (mover), F/Click (disparo), Arrows (apuntar)
	if get_tree():
		get_tree().call_group("zombies", "set_player", self)

	bullet_trail_timer.wait_time = BULLET_TRAIL_TIME
	bullet_trail_timer.one_shot = true
	if not bullet_trail_timer.timeout.is_connected(_on_BulletTrailTimer_timeout):
		bullet_trail_timer.timeout.connect(_on_BulletTrailTimer_timeout)

	raycast.enabled = true
	screen_size = get_viewport_rect().size

func _act(suffix: String) -> String:
	# Devuelve "pX_suffix" si existe; si no, "suffix" genérico
	if input_prefix != "":
		var a := "%s_%s" % [input_prefix, suffix]
		if InputMap.has_action(a):
			return a
	return suffix

func _physics_process(_delta: float) -> void:
	# ===== Aiming: prioridad Flechas -> Mouse -> último
	var aim_x := Input.get_action_strength(_act("aim_right")) - Input.get_action_strength(_act("aim_left"))
	var aim_y := Input.get_action_strength(_act("aim_down"))  - Input.get_action_strength(_act("aim_up"))
	var key_aim := Vector2(aim_x, aim_y)

	var mouse_dir := (get_global_mouse_position() - bullet_spawn_point.global_position).normalized()
	var aim_dir := Vector2.ZERO
	if key_aim.length() > 0.001:
		aim_dir = key_aim.normalized()
	elif mouse_dir != Vector2.ZERO:
		aim_dir = mouse_dir
	else:
		aim_dir = _last_aim_dir

	_last_aim_dir = aim_dir
	rotation = aim_dir.angle()

	# ===== Movimiento (WASD) relativo al aim
	var move_x := Input.get_action_strength(_act("move_right")) - Input.get_action_strength(_act("move_left"))
	var move_y := Input.get_action_strength(_act("move_up"))    - Input.get_action_strength(_act("move_down"))
	# Convención: W=adelante (+Y local), S=atrás (-Y), A/D strafe izquierda/derecha
	# Base local: forward = aim_dir, right = aim_dir rotado -90°
	var right_dir := aim_dir.rotated(-PI * 0.5)
	var move_world := (aim_dir * move_y) + (right_dir * move_x)
	var move_vec := move_world.normalized() if move_world.length() > 0.001 else Vector2.ZERO

	anim = "idle" if move_vec == Vector2.ZERO else "move"
	velocity = move_vec * MOVE_SPEED
	move_and_slide()

	# Clamp a pantalla (margen 40)
	if screen_size == Vector2.ZERO:
		screen_size = get_viewport_rect().size
	global_position.x = clamp(global_position.x, 40.0, screen_size.x - 40.0)
	global_position.y = clamp(global_position.y, 40.0, screen_size.y - 40.0)

	# ===== Disparo (hitscan) – usa aim_dir (flechas/mouse)
	if Input.is_action_just_pressed(_act("shoot")):
		anim = "shoot"
		bullet_trail_timer.start()

		var local_from: Vector2 = bullet_spawn_point.position
		var local_to: Vector2 = aim_dir * 2000.0
		raycast.position = bullet_spawn_point.position
		raycast.target_position = local_to
		raycast.force_raycast_update()

		if raycast.is_colliding():
			var coll: Object = raycast.get_collider()
			var hit_point: Vector2 = to_local(raycast.get_collision_point())
			_draw_bullet_trail(local_from, hit_point)
			# Solo “mata” si el collider tiene método kill_zombie (balas NO dañan jugadores)
			if coll and coll.has_method("kill_zombie"):
				coll.kill_zombie()
		else:
			_draw_bullet_trail(local_from, local_from + aim_dir * 50.0)

	# Al soltar disparo, borra trail si existe
	if Input.is_action_just_released(_act("shoot")):
		if is_instance_valid(_trail):
			_trail.queue_free()

	# Animación
	sprite.play(anim)

func kill_player() -> void:
	get_tree().reload_current_scene()

func _draw_bullet_trail(local_from: Vector2, local_to: Vector2) -> void:
	if is_instance_valid(_trail):
		_trail.queue_free()
	_trail = Line2D.new()
	_trail.points = PackedVector2Array([local_from, local_to])
	_trail.width = 2.0
	_trail.default_color = Color(BULLET_TRAIL_COLOR)
	add_child(_trail)

# Señal conectada en _ready()
func _on_BulletTrailTimer_timeout() -> void:
	bullet_trail_timer.stop()
	if is_instance_valid(_trail):
		_trail.queue_free()

# ====== Helpers: asegurar Input Map ======
func _setup_inputs() -> void:
	# Movimiento (WASD). Si ya existen, se respetan.
	_ensure_action_with_keys("move_up",    [KEY_W])
	_ensure_action_with_keys("move_down",  [KEY_S])
	_ensure_action_with_keys("move_left",  [KEY_A])
	_ensure_action_with_keys("move_right", [KEY_D])
	# Disparo genérico: mouse izq
	_ensure_action_with_mouse("shoot", MOUSE_BUTTON_LEFT)

	# Apuntar con flechas
	_ensure_action_with_keys("aim_up",    [KEY_UP])
	_ensure_action_with_keys("aim_down",  [KEY_DOWN])
	_ensure_action_with_keys("aim_left",  [KEY_LEFT])
	_ensure_action_with_keys("aim_right", [KEY_RIGHT])

	# Si hay prefijo (p1, p2…), crea su set también
	if input_prefix != "":
		_ensure_action_with_keys("%s_move_up"    % input_prefix, [KEY_W])
		_ensure_action_with_keys("%s_move_down"  % input_prefix, [KEY_S])
		_ensure_action_with_keys("%s_move_left"  % input_prefix, [KEY_A])
		_ensure_action_with_keys("%s_move_right" % input_prefix, [KEY_D])
		_ensure_action_with_keys("%s_shoot"      % input_prefix, [KEY_F])  # cambia F si quieres

		_ensure_action_with_keys("%s_aim_up"    % input_prefix, [KEY_UP])
		_ensure_action_with_keys("%s_aim_down"  % input_prefix, [KEY_DOWN])
		_ensure_action_with_keys("%s_aim_left"  % input_prefix, [KEY_LEFT])
		_ensure_action_with_keys("%s_aim_right" % input_prefix, [KEY_RIGHT])

func _ensure_action_with_keys(action_name: String, keycodes: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for code in keycodes:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		_add_event_if_missing(action_name, ev)

func _ensure_action_with_mouse(action_name: String, button: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	_add_event_if_missing(action_name, ev)

func _add_event_if_missing(action_name: String, ev: InputEvent) -> void:
	for existing in InputMap.action_get_events(action_name):
		if ev is InputEventKey and existing is InputEventKey and ev.physical_keycode == existing.physical_keycode:
			return
		if ev is InputEventMouseButton and existing is InputEventMouseButton and ev.button_index == existing.button_index:
			return
	InputMap.action_add_event(action_name, ev)
