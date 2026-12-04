class_name Controls
## Input bindings, matching EVE Online's defaults where EVE has an equivalent.
## Registered in code so they live in one place (and can be made rebindable later).
##
## EVE-style "hold a key and click" orders (Q/W/E + click, Ctrl+click) are checked as
## held keys at click time in SystemView; only their keys are bound here.

const MAX_SLOT_KEYS := 8

## action -> [keycode, ctrl, alt, shift]
const BINDINGS := {
	"order_approach": [KEY_Q, false, false, false],   # hold + click
	"order_orbit": [KEY_W, false, false, false],      # hold + click
	"order_keep_range": [KEY_E, false, false, false], # hold + click
	"order_warp": [KEY_S, false, false, false],       # hold + click: warp to (EVE)
	"order_dock_jump": [KEY_D, false, false, false],  # hold + click: dock / jump (EVE)
	"order_stop": [KEY_SPACE, true, false, false],    # Ctrl+Space
	"star_map": [KEY_F10, false, false, false],       # F10 (EVE map)
	"feedback": [KEY_F9, false, false, false],        # Playtest: note + screenshot + state
	# Not in EVE (no 2D camera / overview there); harmless extras.
	"camera_follow": [KEY_C, false, false, false],
	"deselect": [KEY_ESCAPE, false, false, false],
	"cycle_target": [KEY_TAB, false, false, false],
	"toggle_help": [KEY_H, false, false, false],
	"open_fitting": [KEY_F, false, true, false],      # Alt+F (EVE)
	"drones_engage": [KEY_F, false, false, false],    # F (EVE)
	"drones_launch": [KEY_F, false, false, true],     # Shift+F (EVE)
	"drones_return": [KEY_R, false, false, true],     # Shift+R (EVE)
}

## EVE: high slots F1-F8, mid slots Alt+F1-F8, low slots Ctrl+F1-F8.
const SLOT_MODIFIER := {ModuleData.Slot.HIGH: "", ModuleData.Slot.MID: "Alt+", ModuleData.Slot.LOW: "Ctrl+"}


static func register() -> void:
	for action in BINDINGS:
		var b: Array = BINDINGS[action]
		_add(action, b[0], b[1], b[2], b[3])
	for i in MAX_SLOT_KEYS:
		_add(slot_action(ModuleData.Slot.HIGH, i), KEY_F1 + i, false, false, false)
		_add(slot_action(ModuleData.Slot.MID, i), KEY_F1 + i, false, true, false)
		_add(slot_action(ModuleData.Slot.LOW, i), KEY_F1 + i, true, false, false)


static func slot_action(slot: ModuleData.Slot, index: int) -> String:
	return "module_%s_%d" % [ModuleData.Slot.keys()[slot].to_lower(), index + 1]


## Text shown on module buttons, e.g. "F2" or "Alt+F1".
static func slot_label(slot: ModuleData.Slot, index: int) -> String:
	return "%sF%d" % [SLOT_MODIFIER[slot], index + 1]


## True while the key bound to `action` is held (for hold-and-click orders).
static func held(action: String) -> bool:
	return Input.is_action_pressed(action)


static func _add(action: String, key: Key, ctrl: bool, alt: bool, shift: bool) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.ctrl_pressed = ctrl
	ev.alt_pressed = alt
	ev.shift_pressed = shift
	InputMap.action_add_event(action, ev)
