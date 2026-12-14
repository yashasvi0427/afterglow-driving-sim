extends "res://src/game/pursuit.gd"
## Test driver. Only the public control interface is used during a take.
const Drive=preload("res://src/game/drive.gd")
var game:Drive

func bind(drive:Drive,back:bool,kmh:float) -> void:
	game=drive
	assign(game.player,game.driver,game.course,back,kmh)

func follow() -> void:
	chase(game.station,game.lateral)
