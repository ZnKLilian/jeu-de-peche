class_name InputSetup
extends RefCounted
## Actions de jeu, définies par position physique des touches :
## Z/Q/S/D sur un clavier AZERTY et W/A/S/D sur un QWERTY sont les mêmes touches.

const BINDINGS := {
	&"move_forward": [KEY_W, KEY_UP],
	&"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"run": [KEY_SHIFT],
	&"interact": [KEY_E],
	&"offering": [KEY_R],
	&"toggle_view": [KEY_V],
	&"inspect": [KEY_F],
	&"shop": [KEY_TAB],
	&"collection": [KEY_C],
	&"toggle_hints": [KEY_H],
	&"travel": [KEY_T],
	&"pause": [KEY_ESCAPE],
	&"end_round": [KEY_ENTER, KEY_KP_ENTER],
	&"mod_menu": [KEY_F8],
	&"fish_action": [KEY_SPACE],
}
## Actions qui répondent aussi à un bouton de souris.
const MOUSE_BINDINGS := {
	&"fish_action": [MOUSE_BUTTON_LEFT],
}


static func setup() -> void:
	for action: StringName in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)
		for button: int in MOUSE_BINDINGS.get(action, []):
			var mb := InputEventMouseButton.new()
			mb.button_index = button as MouseButton
			InputMap.action_add_event(action, mb)


## Lettre réellement imprimée sur la touche à la position physique donnée (ex. Z pour W en AZERTY).
static func key_label(physical: Key) -> String:
	var k: Key = DisplayServer.keyboard_get_keycode_from_physical(physical)
	return OS.get_keycode_string(k if k != KEY_NONE else physical)


static func movement_label() -> String:
	return key_label(KEY_W) + key_label(KEY_A) + key_label(KEY_S) + key_label(KEY_D)
