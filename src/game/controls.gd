extends Node
## Runs when paused, independently of the simulation, to allow scene changes.
signal shortcut(k:Key)
signal drag(event:InputEvent)
signal gamepad(id:int)
const PAD := {JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_C,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_B:KEY_T,
	JOY_BUTTON_DPAD_LEFT:KEY_1,JOY_BUTTON_DPAD_UP:KEY_2,JOY_BUTTON_DPAD_RIGHT:KEY_3,JOY_BUTTON_DPAD_DOWN:KEY_H}

func _ready() -> void:
	name = "Bindings"
	process_mode = PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(update_pad)
	update_pad(0,false)

func update_pad(_id:int,_on:bool) -> void:
	var devices := Input.get_connected_joypads()
	gamepad.emit(devices[0] if devices.size()>0 else -1)

func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k:Key = event.physical_keycode if event.physical_keycode!=0 else event.keycode
		shortcut.emit(k)
	elif event is InputEventMouse:
		drag.emit(event)
	elif event is InputEventJoypadButton and event.pressed and PAD.has(event.button_index):
		shortcut.emit(PAD[event.button_index])
