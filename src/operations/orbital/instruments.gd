## Scale-labelled vector instruments for the two crew stations.
extends Control

const SIM := preload("res://src/operations/orbital/exercise.gd")
const KIT := preload("res://src/operations/kit.gd")
const INK := KIT.TEXT
const DIM := KIT.DIM
const GREEN := KIT.MINT
const GOLD := KIT.AMBER
const BLUE := KIT.BLUE
const ALERT := Color("ff947b")
const OCEAN := Color("0c273d")
const GRID := Color("1b3b49")
const PLATE := Color("07131d")
const LO := Color("436272")
var sim: SIM
var _meter_x := 0.0
var _chart := Rect2()
var _trace: Array[Vector3] = []
var _time := -1.0
var _id := ""
var _font: Font


func _init() -> void:
	custom_minimum_size = Vector2(0, 226)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func display(model: SIM) -> void:
	sim = model
	if model.data.id != _id or model.s.time < _time:
		_trace.clear()
		_time = -1.0
		_id = model.data.id
	if model.data.kind == "endurance" and model.s.time >= _time + 0.10:
		_trace.append(Vector3(model.s.time, model.s.pressure, model.s.battery))
		_time = model.s.time
	queue_redraw()


func _line(a: Vector2, b: Vector2, colour: Color, width := 1.0) -> void:
	draw_line(a, b, colour, width, true)


func _text(at: Vector2, words: String, colour := INK, scale := 14, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, at, words, align, width, scale, colour)


func _circle(at: Vector2, r: float, colour: Color, width := 1.0) -> void:
	draw_arc(at, r, 0, TAU, 80, colour, width, true)


func _meter(row: int, legend: String, value: String, colour := INK, ratio := -1.0) -> void:
	var y := 51 + 46 * row
	var w := size.x - _meter_x - 16
	_text(Vector2(_meter_x, y), legend.to_upper(), DIM, 11, w)
	_text(Vector2(_meter_x, y + 20), value, colour, 16, w)
	if ratio >= 0.0:
		draw_rect(Rect2(_meter_x, y + 25, w, 3), GRID)
		draw_rect(Rect2(_meter_x, y + 25, w * clampf(ratio,0,1), 3), colour)


func _draw() -> void:
	if not sim or size.x < 300:
		return
	_font = get_theme_default_font()
	_meter_x = size.x - clampf(0.30*size.x, 184.0, 235.0)
	_chart = Rect2(15,34,_meter_x - 45,size.y - 51)
	var s := sim.s
	var d := sim.data
	var status_colour := {"running":GREEN, "brief":BLUE, "paused":GOLD, "complete":GREEN, "failed":ALERT}
	draw_style_box(KIT.surface(PLATE, Color("2b4f5c"),0), Rect2(Vector2.ZERO,size))
	_line(Vector2(1,30),Vector2(size.x - 1,30),GRID)
	_line(Vector2(_meter_x - 15,30),Vector2(_meter_x - 15,size.y - 1),GRID)
	draw_circle(Vector2(15,16),3.5,status_colour[s.mode],true,-1,true)
	_text(Vector2(26,21), str(s.mode).to_upper(), status_colour[s.mode], 12)
	_text(Vector2(113,21), d.date + "   /   " + d.target, DIM, 12)
	_text(Vector2(_meter_x,21), "T+%02d:%02d  ·  %d inputs" % [floori(s.time/60), floori(s.time)%60, s.count], INK, 13)
	if d.kind != "endurance":
		for i in 70:
			var star := Vector2(fposmod(13.1 + i*52.17, _chart.size.x), fposmod(11 + i*17.42, _chart.size.y))
			draw_circle(_chart.position + star, 0.85 if i % 4 == 0 else 0.55, LO)
	match d.kind:
		"burn": _burn_chart(s,d)
		"eva": _eva_chart(s,d)
		"approach": _radar(s,d)
		"endurance": _power(s,d)


## Exaggerate altitude above a shared perigee to make the small changes
## legible. Eccentric anomaly follows Kepler's equation during the coast.
func _burn_chart(s: Dictionary, d: Dictionary) -> void:
	var centre := _chart.get_center()
	var surface := 35.0
	var scale := (0.44 * _chart.size.y - surface - 10.0) / (70.0 if d.id == "g3" else 1150.0)
	var forecast := sim.predicted_apogee()
	var minimum: float = s.peri
	var rp := surface + 10.0
	var orbit_x := minf(0.46*_chart.size.x - rp, 112.0)
	draw_circle(centre,surface,OCEAN,true,-1,true)
	_circle(centre,surface,BLUE,1.5)
	for j in range(-2,3):
		var points := PackedVector2Array()
		for i in 25:
			var lat := PI*(i/24.0 - 0.5)
			points.append(centre + surface*Vector2(cos(lat)*j*0.39, sin(lat)))
		draw_polyline(points, Color("1c4860"),1.0,true)
	for j in range(-2,3):
		var chord := surface*sqrt(1.0-pow(j/3.0,2))
		_line(centre + Vector2(-chord,surface*j/3.0),centre + Vector2(chord,surface*j/3.0),Color("1c4860"))
	# Actual, goal, preview. A dashed line is always a future orbit.
	var paths: Array = [[s.apogee, BLUE, false], [sim.goal(), GOLD, true], [forecast, GREEN, true]]
	for path in paths:
		if path[0] == forecast and path[1] == GREEN and s.command == 0.0:
			continue
		var ra := rp + clampf((path[0]-minimum)*scale,-19.0,orbit_x)
		var prev := centre + Vector2(rp,0)
		for i in range(1,121):
			var e := TAU*i/120.0
			var current := centre + Vector2((rp-ra)/2 + (ra+rp)*cos(e)/2, sqrt(rp*ra)*sin(e))
			if not path[2] or i%4 < 2:
				_line(prev,current,path[1],1.5)
			prev = current
	var mean: float = TAU*(1 - s.coast/SIM.COAST)
	var eccentricity: float = (s.apogee-s.peri)/(2*SIM.EARTH_KM + s.apogee + s.peri)
	var anomaly := mean
	for i in 6:
		anomaly = mean + eccentricity*sin(anomaly)
	var ra := rp + clampf((s.apogee-minimum)*scale,-19.0,orbit_x)
	var ship := centre + Vector2((rp-ra)/2+(ra+rp)*cos(anomaly)/2,sqrt(rp*ra)*sin(anomaly))
	draw_circle(ship,5,INK,true,-1,true)
	_circle(ship,9,GREEN)
	_text(_chart.position + Vector2(0,15), "ACTUAL", BLUE, 12)
	_text(_chart.position + Vector2(69,15), "GOAL", GOLD, 12)
	_text(_chart.position + Vector2(122,15), "PLAN", GREEN, 12)
	_text(Vector2(_chart.position.x,_chart.end.y+5), "Altitude exaggerated   ·   Perigee %.0f km" % s.peri,DIM,12)
	var in_coast: bool = s.coast > 0
	_meter(0,"Orbit apogee","%.1f km" % s.apogee,BLUE)
	_meter(1,"Goal · ±%.0f km" % d.tolerance_km, "%.0f km" % sim.goal(),GOLD)
	_meter(2,"Plan" if not in_coast else "Elapsed orbital time",
			"%.1f km" % forecast if not in_coast else "%.1f min" % (s.orbital_time/60),
			GREEN if absf(forecast - sim.goal()) <= d.tolerance_km else INK)
	_meter(3, ("Armed" if s.armed else "Δv") + "  ·  %.1f left" % s.reserve,
			"%+.1f m/s" % (s.signed if in_coast else s.command), GOLD if s.armed else GREEN, s.reserve/d.budget)


func _power(s: Dictionary,d: Dictionary) -> void:
	var chart := _chart.grow_individual(-12,-36,-8,-13)
	var days: float = s.time / d.seconds_per_day
	for i in 9:
		var x := chart.position.x + chart.size.x*i/8.0
		_line(Vector2(x, chart.position.y),Vector2(x,chart.end.y),GRID)
		_text(Vector2(x-4,chart.end.y+18),str(i),DIM,11)
	for i in 5:
		var y := chart.end.y - chart.size.y*i/4.0
		_line(Vector2(chart.position.x,y), Vector2(chart.end.x,y),GRID)
	draw_rect(Rect2(chart.position.x,chart.end.y - 0.22*chart.size.y,chart.size.x,0.22*chart.size.y), Color("50282762"))
	_text(_chart.position + Vector2(0,17),"PRESSURE",BLUE,12)
	_text(_chart.position + Vector2(92,17),"CHARGE",GREEN,12)
	_text(_chart.position + Vector2(169,17),"MISSION DAYS",DIM,12)
	var gas := PackedVector2Array()
	var batt := PackedVector2Array()
	for sample in _trace:
		var x: float = chart.position.x + chart.size.x*sample.x/(d.days*d.seconds_per_day)
		gas.append(Vector2(x,chart.end.y - chart.size.y*sample.y/100.0))
		batt.append(Vector2(x,chart.end.y - chart.size.y*sample.z/100.0))
	if gas.size() > 1:
		draw_polyline(gas,BLUE,2.0,true)
		draw_polyline(batt,GREEN,2.0,true)
	var now_x := chart.position.x + chart.size.x*days/8
	draw_circle(Vector2(now_x,chart.end.y - chart.size.y*s.battery/100),3.75,GREEN)
	draw_circle(Vector2(now_x,chart.end.y - chart.size.y*s.pressure/100),3.75,BLUE)
	_meter(0,"Time in orbit","%.1f / %.0f days" % [days,d.days],INK,days/d.days)
	_meter(1,"O₂ pressure","%.0f%%" % s.pressure,BLUE if s.pressure>=40 else ALERT,s.pressure/100.0)
	_meter(2,"Battery","%.0f%%   %+.1f%%/s" % [s.battery,s.power],GREEN if s.battery >= 30 else ALERT,s.battery/100.0)
	_meter(3,"Science data","%.1f / %.0f days" % [s.science_days,d.science_goal],GOLD,s.science_days/d.science_goal)


func _radar(s: Dictionary, d: Dictionary) -> void:
	var centre := _chart.get_center()
	var r := _chart.size.y*0.43
	var attitude: bool = s.docked or s.fault
	var visual_lock: bool = s.radar or attitude
	var goal := 0.16 if d.docking else 0.5
	var range_scale := clampf(0.12*s.y, goal*2.6, 4.0)
	var offset := Vector2(-s.x,s.z)
	var mark := centre + (offset/range_scale).limit_length(1.0)*r
	_line(centre - Vector2(r+16,0),centre + Vector2(r+16,0),LO)
	_line(centre - Vector2(0,r+9),centre + Vector2(0,r+9),LO)
	for i in range(1,5):
		_circle(centre, r*i/4.0, GRID)
	for i in 36:
		var dir := Vector2.RIGHT.rotated(TAU * i / 36.0)
		_line(centre+dir*r,centre+dir*(r - (8.0 if i%3==0 else 4.0)), DIM if i%3==0 else LO)
	if attitude:
		# Fixed vehicle reference and moving horizon show roll without
		# rotating the camera or any part of the user's view.
		var angle: float = deg_to_rad(-s.roll)
		var tangent := Vector2.RIGHT.rotated(angle)
		var up := Vector2.UP.rotated(angle)
		var bottom := PackedVector2Array()
		for i in 41:
			bottom.append(centre + tangent.rotated(PI*i/40.0)*(r - 10))
		draw_colored_polygon(bottom, OCEAN)
		_line(centre - tangent*(r-10), centre + tangent*(r-10), BLUE, 2)
		_line(centre - up*12,centre+up*36, BLUE, 2)
		_line(centre - Vector2(40,0),centre - Vector2(10,0),GOLD,3)
		_line(centre + Vector2(10,0),centre + Vector2(40,0),GOLD,3)
		_circle(centre,6.0, GOLD,2)
		_text(_chart.position+Vector2(0,16),"ROLL",GOLD,12)
	elif visual_lock:
		_circle(centre,r*goal/range_scale,GREEN,1.5)
		var projected := mark + (Vector2(-s.vx,s.vz)*3.0*r/range_scale).limit_length(r*0.5)
		_line(mark, projected,GOLD,2)
		draw_circle(mark,8,PLATE)
		_circle(mark,6.5,INK,2)
		if d.docking:
			_circle(mark,3,INK)
			for i in 3:
				var radial := Vector2.UP.rotated(TAU*i/3)
				_line(mark+radial*7,mark+radial*11,INK,2)
		else:
			_line(mark+Vector2(-13,0),mark+Vector2(13,0),INK)
			_line(mark+Vector2(0,-12),mark+Vector2(0,12),INK)
		_text(_chart.position+Vector2(0,16),"TARGET",GREEN,12)
		_text(Vector2(_chart.position.x,_chart.end.y+5),"±%.2f m" % range_scale,DIM,12)
	else:
		_line(centre, centre+Vector2.RIGHT.rotated(s.time)*r,BLUE)
		_text(_chart.position+Vector2(0,16),"STANDBY",GOLD,12)
	if attitude:
		_meter(0,"Configuration","Coupled" if s.docked else "Separated",INK)
		_meter(1,"Roll rate","%+.1f°/s" % s.spin,ALERT if absf(s.spin) > 40 else BLUE,absf(s.spin)/240.0)
		_meter(2,"OAMS","Isolated" if s.isolated else ("Runaway" if s.fault else "Nominal"),GOLD if s.fault and not s.isolated else GREEN)
		_meter(3,"RCS reserve","%.1f s" % s.jet_time, GREEN,s.jet_time/4)
	else:
		var approach_colour := ALERT if (d.docking and s.vy < -0.20) or (not d.docking and s.y < 4.0 and s.vy < -0.1) else GREEN
		_meter(0,"Axial  ·  Δv %.2f left" % s.reserve,"%.2f m" % s.y if visual_lock else "Acquire radar",BLUE)
		_meter(1,"Closing rate","%+.2f m/s" % -s.vy if visual_lock else "—",approach_colour)
		_meter(2,"Port offset" if d.docking else "Axis offset","%.2f m" % sim.aim_error() if visual_lock else "—",GREEN if sim.aim_error()<=goal else GOLD)
		if d.docking:
			_meter(3,"Docking latch","Armed" if s.latch else "Safe", GOLD if s.latch else DIM)
		else:
			_meter(3,"Stable hold","%.1f / 5 s" % s.hold,GREEN,s.hold/5)


func _eva_chart(s: Dictionary, d: Dictionary) -> void:
	var hatch := _chart.get_center()
	hatch.x = _chart.position.x + 68
	var span := _chart.end.x - 34 - hatch.x
	var scale: float = span / d.tether_m
	var target := hatch + Vector2(d.work_m * scale,0)
	# Gemini side profile and the EVA hatch. The display is an
	# instrument schematic, so the capsule and astronaut are enlarged.
	var shell := PackedVector2Array()
	for offset in [Vector2(-60,-30),Vector2(-40,-30),Vector2(4,-11),Vector2(4,11),Vector2(-40,30),Vector2(-60,30)]:
		shell.append(hatch+offset)
	draw_colored_polygon(shell,Color("233e50"))
	shell.append(shell[0])
	draw_polyline(shell,BLUE,1.8,true)
	_line(hatch+Vector2(-42,-31),hatch+Vector2(-42,31),INK,3)
	draw_rect(Rect2(hatch+Vector2(-31,-14),Vector2(12,12)),BLUE)
	var door := hatch + Vector2(4,-11)
	_line(door, door + (Vector2(-9,-22) if s.hatch else Vector2(0,22)),GREEN if s.hatch else GOLD,3)
	if d.rails:
		_line(hatch+Vector2(0,19),target+Vector2(15,19),LO,3)
		for i in range(1,SIM.STEPS+1):
			var grip := hatch+Vector2(sim.grip_m(i)*scale,19)
			draw_circle(grip,4.4, GREEN if i==s.clip else BLUE,true,-1,true)
		draw_rect(Rect2(target + Vector2(-8,27),Vector2(16,16)),GREEN if s.restraint else GOLD,false,2)
	else:
		_circle(target,scale*0.55,GREEN if sim.can_photograph() else GOLD)
		for i in 4:
			var r := Vector2.RIGHT.rotated(i*PI/2)
			_line(target + r*0.55*scale,target+r*(0.55*scale+8),GOLD)
	_text(_chart.position + Vector2(0,17),"EVA  /  "+("HANDHOLDS" if d.rails else "FREE FLOAT"),BLUE,12)
	_text(Vector2(_chart.position.x,_chart.end.y+5), "TETHER   " + ["STOPPED", "PAY OUT", "REEL IN"][int(s.line)],GOLD,12)
	_text(Vector2(target.x-57,hatch.y+66),"TASK DONE" if s.work else d.target, GREEN if s.work else GOLD,11,114,HORIZONTAL_ALIGNMENT_CENTER)
	if s.out:
		var suit := hatch+Vector2(s.x*scale,s.y*scale)
		var sag := clampf(s.rope - s.x,0,3)*13.0
		var cord := PackedVector2Array()
		for i in 31:
			cord.append(hatch.lerp(suit,i/30.0) - Vector2(0,sin(PI*i/30.0)*sag))
		draw_polyline(cord,GREEN if s.strain<=0.1 else ALERT,1.5,true)
		var lean := sin((1.0-s.travel)*PI)*5.0
		draw_rect(Rect2(suit+Vector2(-7,-7),Vector2(14,16)),INK)
		draw_circle(suit-Vector2(0,14),7.5,INK,true,-1,true)
		draw_rect(Rect2(suit+Vector2(-4,-17),Vector2(10,6)),Color("947140"))
		for sign_i in [-1,1]:
			var hip := suit+Vector2(4*sign_i,6)
			var knee := hip+Vector2(3*sign_i+lean,6)
			_line(hip,knee,INK,4)
			_line(knee,knee+Vector2(-lean,6),INK,4)
			var shoulder := suit+Vector2(5*sign_i,-4)
			var elbow := shoulder+Vector2(5*sign_i,5)
			_line(shoulder,elbow,INK,3)
			_line(elbow,elbow+Vector2(3*sign_i,5 if d.rails else -5),INK,3)
	_meter(0,"Hatch","Open" if s.hatch else "Closed",GOLD if s.hatch else GREEN)
	_meter(1,"Position  /  line","%.2f / %.1f m" % [s.x,s.rope],BLUE,s.rope/d.tether_m)
	if d.rails:
		_meter(2,"Handholds", "Secured" if s.restraint else "%d / %d" % [s.clip,SIM.STEPS], GREEN, float(s.clip)/SIM.STEPS)
	else:
		_meter(2,"Drift  ·  jet %.1f left" % s.reserve,"%+.2f m/s" % s.vx,GREEN if absf(s.vx)<=0.25 else GOLD)
	_meter(3,"Suit reserve","%.0f s" % s.oxygen,GREEN if s.oxygen > 30 else ALERT,s.oxygen/d.oxygen_s)
