class_name RaceManager
extends Node
## Máquina de estados de una carrera: preparación → cuenta atrás → carrera →
## final. Solo lleva reglas y tiempo; no conoce escenas ni motos concretas,
## por eso sirve igual para offline y para la réplica local de una carrera online.
##
## Regla de checkpoints: se aceptan en orden estricto, así nadie puede saltarse
## partes de la pista. La meta solo vale si se han cruzado todos.

signal state_changed(new_state: State)
signal countdown_tick(value: int)   ## 3, 2, 1, 0 (= GO)
signal race_started
signal checkpoint_passed(index: int, time: float)
signal race_finished(result: RaceResult)
signal lap_completed(lap: int, time: float)   ## Empieza la vuelta `lap` (2, 3...).

enum State { PREPARING, COUNTDOWN, RACING, FINISHED }

const COUNTDOWN_SECONDS := 3

var state: State = State.PREPARING
var elapsed: float = 0.0
var checkpoint_total: int = 0
## Último checkpoint válido (-1 = salida). Es donde reaparece el jugador.
var last_checkpoint: int = -1
var crashes: int = 0
var coins_collected: int = 0
var laps_total: int = 1
var lap: int = 1
var lap_times: Array[float] = []

var _countdown_left: float = 0.0
var _last_tick: int = -1
## Modo online: la salida y el cronómetro siguen el reloj del servidor.
var _online_clock: Callable = Callable()
var _online_start_ms: int = 0


func setup(p_checkpoint_total: int) -> void:
	checkpoint_total = p_checkpoint_total
	reset()


func reset() -> void:
	_online_clock = Callable()
	state = State.PREPARING
	elapsed = 0.0
	last_checkpoint = -1
	crashes = 0
	coins_collected = 0
	lap = 1
	lap_times.clear()
	_last_tick = -1
	state_changed.emit(state)


## Empieza la cuenta atrás. Con `skip_countdown` arranca de inmediato (tests).
func begin(skip_countdown: bool = false) -> void:
	if skip_countdown:
		_start_race()
		return
	state = State.COUNTDOWN
	_countdown_left = float(COUNTDOWN_SECONDS)
	_last_tick = -1
	state_changed.emit(state)


## Online: programa la salida en el instante `start_server_msec` del reloj del
## servidor. Todos los clientes arrancan a la vez (salvo el jitter de la red).
func begin_at(start_server_msec: int, server_clock: Callable) -> void:
	_online_clock = server_clock
	_online_start_ms = start_server_msec
	state = State.COUNTDOWN
	_last_tick = -1
	state_changed.emit(state)


func is_racing() -> bool:
	return state == State.RACING


func _physics_process(delta: float) -> void:
	if _online_clock.is_valid():
		_online_process()
		return
	match state:
		State.COUNTDOWN:
			_countdown_left -= delta
			var shown := maxi(0, ceili(_countdown_left))
			if shown != _last_tick:
				_last_tick = shown
				countdown_tick.emit(shown)
			if _countdown_left <= 0.0:
				_start_race()
		State.RACING:
			elapsed += delta


func _online_process() -> void:
	var rel_ms: int = int(_online_clock.call()) - _online_start_ms
	if state == State.COUNTDOWN:
		var shown := clampi(ceili(float(-rel_ms) / 1000.0), 0, COUNTDOWN_SECONDS)
		if rel_ms < 0 and shown != _last_tick:
			_last_tick = shown
			countdown_tick.emit(shown)
		if rel_ms >= 0:
			_start_race()
	if state == State.RACING:
		elapsed = maxf(0.0, float(rel_ms) / 1000.0)


func _start_race() -> void:
	state = State.RACING
	elapsed = 0.0
	state_changed.emit(state)
	if _last_tick != 0:
		_last_tick = 0
		countdown_tick.emit(0)
	race_started.emit()


## Devuelve true si el checkpoint era el siguiente esperado.
func register_checkpoint(index: int) -> bool:
	if state != State.RACING or index != last_checkpoint + 1:
		return false
	last_checkpoint = index
	checkpoint_passed.emit(index, elapsed)
	return true


func register_crash() -> void:
	if state == State.RACING:
		crashes += 1


func register_coin() -> void:
	if state == State.RACING:
		coins_collected += 1


## Devuelve true si la meta fue válida (todos los checkpoints cruzados).
func register_finish(track_id: StringName, vehicle_id: StringName) -> bool:
	if state != State.RACING or last_checkpoint != checkpoint_total - 1:
		return false
	if lap < laps_total:
		lap_times.append(elapsed)
		lap += 1
		last_checkpoint = -1
		lap_completed.emit(lap, elapsed)
		return false
	state = State.FINISHED
	state_changed.emit(state)
	var res := RaceResult.new()
	res.track_id = track_id
	res.vehicle_id = vehicle_id
	res.finished = true
	res.time = elapsed
	res.checkpoints_reached = last_checkpoint + 1
	res.crashes = crashes
	res.coins_collected = coins_collected
	race_finished.emit(res)
	return true
