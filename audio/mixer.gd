extends Node

const Foley = preload("res://audio/foley.gd")
var bank: Dictionary
var nature: AudioStreamPlayer
var music: AudioStreamPlayer
var players: Array[AudioStreamPlayer] = []
var wake: AudioStreamPlayer
var breeze: AudioStreamPlayer
var pier: AudioStreamPlayer
var sources: Array[AudioStream] = []
var next_creak := 7.5
var metal := false
var slot := 0
var sfx := 0.8
var current := -1

func _player() -> AudioStreamPlayer:
	var n := AudioStreamPlayer.new()
	add_child(n)
	return n

func _ready() -> void:
	bank = Foley.build()
	for i in 9: players.append(_player())
	nature = _player()
	pier = _player()
	sources = [preload("res://audio/wood.wav"),preload("res://audio/metal.wav")]
	wake = _player()
	breeze = _player()
	wake.volume_db = -80
	breeze.volume_db = -80
	play_loop(wake,"res://audio/skim.wav")
	play_loop(breeze,"res://audio/air.wav")
	stop_motion()
	music = _player()
	play_loop(music,"res://audio/horizon.wav")

func play_loop(channel:AudioStreamPlayer,path:String) -> void:
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStreamWAV
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		channel.stream = stream
		channel.play()

func configure(options:Dictionary,place:int) -> void:
	nature.volume_db = linear_to_db(maxf(0.00001,options.ambient*0.52))
	pier.volume_db = linear_to_db(maxf(0.00001,options.ambient*0.30))
	music.volume_db = linear_to_db(maxf(0.00001,options.music*0.55))
	sfx = options.sfx
	if current != place:
		pier.stop()
		next_creak = randf_range(5.5,11.0)
		metal = false
		current = place
		play_loop(nature,"res://audio/nature/%d.wav"%place)

func _process(dt:float) -> void:
	if current!=5 or nature.stream_paused: return
	next_creak -= dt
	if next_creak>0: return
	pier.stream = sources[int(metal)]
	pier.pitch_scale = randf_range(0.88,1.08)
	pier.play()
	next_creak = randf_range(13.0,24.0) if metal else randf_range(9.0,17.0)
	metal = not metal

func _exit_tree() -> void:
	for player in players+[nature,music,wake,breeze,pier]:
		player.stop()
		player.stream = null
	bank.clear()

func suspend(value:bool) -> void:
	pier.stream_paused = value
	wake.stream_paused = value
	breeze.stream_paused = value
	nature.stream_paused = value
	music.stream_paused = value
	for player in players:
		player.stream_paused = value

func play(key:String,gain:=1.0,pitch:=1.0) -> void:
	if sfx<0.005 or not bank.has(key): return
	var n := players[slot]
	slot = (slot+1)%players.size()
	n.stream = bank[key]
	n.pitch_scale = pitch
	n.volume_db = linear_to_db(maxf(0.00001,gain*sfx*0.63))
	n.play()
func stop_motion() -> void:
	for player in [wake,breeze]:
		player.stop()
		player.volume_db = -80

func motion(speed:float,riding:bool,sinking:bool,dt:float) -> void:
	var pace := clampf(speed/54.0,0,1)
	var k := 1.0-exp(-dt*17.0)
	var silent := sinking or sfx<0.005
	var spray := (0.25+0.55*pace) if riding and not silent else 0.0
	var air := pace*0.49 if not silent and not riding else 0.0
	for player in [wake,breeze]:
		var gain := sfx * (spray if player==wake else air)
		var level := lerpf(db_to_linear(player.volume_db),gain,k)
		player.pitch_scale = lerpf(player.pitch_scale,(0.77+0.71*pace if player==wake else 0.83+0.91*pace),k)
		player.volume_db = linear_to_db(maxf(0.00001,level))
		if level>0.001 and not player.playing: player.play()
		if level<=0.001 and player.playing: player.stop()
