extends RefCounted

var tracking := false
var origin := Vector2.ZERO
var current := Vector2.ZERO
var start_ms := 0
var peak := 0.0
var level := 0

func begin(pos:Vector2) -> void:
	tracking = true
	origin = pos
	current = pos
	start_ms = Time.get_ticks_msec()
	peak = 0.0
	level = 0

func travel() -> float:
	return maxf(0,origin.y-current.y)

func direction() -> float:
	return clampf((current.x-origin.x)/maxf(travel(),90)*1.6,-1,1)

func power() -> float:
	return clampf(travel()/354.0 + peak*0.19,0.0,1.0)

func update(pos:Vector2) -> bool:
	current = pos
	var seconds := maxf((Time.get_ticks_msec()-start_ms)*0.001,0.085)
	peak = maxf(peak,clampf(travel()/seconds/1380.0,0.0,1.0))
	var next := floori(power()*4)
	if next<=level: return false
	level = next
	return true

func release(pos:Vector2) -> Dictionary:
	update(pos)
	tracking = false
	if travel()<48: return {}
	return {"power":power(),"direction":direction(),"angle":clampf(0.27+0.41*peak+0.12*absf(direction()),0,1),"spin":0.76*peak+0.24*power()}