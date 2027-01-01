## Controller haptics (VR_INTERACTION.md §3: "haptic pulse + click audio").
## A short pulse on the controller that caused an interaction:
##   touch   a fingertip crossing actuates a control (switch, button, breaker)
##   grab    a grip closes on a grabbable (stick, T-handle)
##   detent  a held control passes a detent (stick breakout, T-handle axis)
## The pulse goes to the XRController3D the source rides on (the fingertip's
## aim controller or the grabber's grip controller). A tracked hand or the
## desktop rig has no controller, so nothing pulses and nothing is counted.
## Each pulse uses the "haptic" output action of the OpenXR action map.
##
## Publishes: player.haptic_pulses (count), player.haptic.<kind> (count per
##            kind), player.last_haptic (kind)
class_name Haptics
extends RefCounted

const ACTION := "haptic"
## kind -> [amplitude 0..1, duration s]. Frequency 0 lets the runtime choose.
const PULSES := {
	&"touch": [0.5, 0.03],
	&"grab": [0.6, 0.05],
	&"detent": [0.35, 0.02],
}

## False turns every pulse off (tests; a future comfort setting).
static var enabled := true
static var intensity := 1.0


## The controller [param source] rides on, or null (tracked hand, desktop).
static func controller_of(source: Node) -> XRController3D:
	var n := source
	while n != null and not n is XROrigin3D:
		if n is XRController3D:
			return n
		n = n.get_parent()
	return null


## Pulse the controller behind [param source]; true when one was sent.
static func pulse(source: Node, kind: StringName) -> bool:
	if not enabled or intensity <= 0.0 or source == null or not PULSES.has(kind):
		return false
	var c := controller_of(source)
	if c == null:
		return false
	var p: Array = PULSES[kind]
	c.trigger_haptic_pulse(ACTION, 0.0, float(p[0]) * intensity, float(p[1]), 0.0)
	Bus.set_value("player.haptic_pulses", int(Bus.get_value("player.haptic_pulses", 0)) + 1)
	var per_kind := "player.haptic." + String(kind)
	Bus.set_value(per_kind, int(Bus.get_value(per_kind, 0)) + 1)
	Bus.set_value("player.last_haptic", String(kind))
	return true
