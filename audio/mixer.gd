extends Node

const Foley = preload("res://audio/foley.gd")
var bank: Dictionary
var nature: AudioStreamPlayer
var music: AudioStreamPlayer
var players: Array[AudioStreamPlayer] = []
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
	music.volume_db = linear_to_db(maxf(0.00001,options.music*0.55))
	sfx = options.sfx
	if current != place:
		current = place
		play_loop(nature,"res://audio/nature/%d.wav"%place)

func _exit_tree() -> void:
	for player in players+[nature,music]:
		player.stop()
		player.stream = null
	bank.clear()

func suspend(value:bool) -> void:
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