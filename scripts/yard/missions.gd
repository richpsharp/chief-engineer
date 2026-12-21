extends RefCounted
## Outfitting targets for the existing dock trial. No voyage clock.
const Ship = preload("res://scripts/yard/ship.gd")
const JOBS := {
	"ferry":{
		"title":"Shift change","type":"PASSENGER FERRY","destination":"Lumen Station",
		"people":10,"tonnes":0.0,"km":25_400_000,"days":14,
		"brief":"Bring the next watch to Lumen before the station starts its maintenance cycle.",
		"focus":"Berths and life support","hint":"Quarters sleep two. Check how many people the powered scrubbers can support."},
	"freight":{
		"title":"Mirror freight","type":"HEAVY HAUL","destination":"Vela Array",
		"people":2,"tonnes":30.0,"km":57_200_000,"days":21,"trim":2.0,
		"brief":"The mirror blanks ride in open cradles. The observatory allows little steering correction.",
		"focus":"Payload and trim","hint":"A full pod carries 4.6 t. Check Balance as you load. Steering costs forward thrust."},
	"rescue":{
		"title":"Shelter run","type":"EVACUATION","destination":"Haven Ring",
		"people":8,"tonnes":0.0,"km":19_500_000,"days":12,
		"brief":"Debris threatens the stern. Everyone needs shelter and working air if D02 aft vents.",
		"focus":"Pressure isolation","hint":"Use Rooms to vent D02 aft. Trace power to the scrubbers and check the occupied bunks."},
	"rush":{
		"title":"Closing window","type":"EXPRESS DELIVERY","destination":"Kite Yard",
		"people":6,"tonnes":18.0,"km":24_900_000,"days":10,
		"brief":"A drydock is drifting. Get the repair team and their steel there before the tugs depart.",
		"focus":"Sustained thrust","hint":"Compare thrust and temperature during a loaded burn. Check trim and gross mass too."}
}
const BREACH_DECK := 1
const BREACH_X := 440.0 # The aft end of D02, independent of the installed equipment.


# kN / tonnes gives m/s². From rest, burn to the midpoint then brake
# at the same rate. The deadline applies to the flight, not yard time.
static func travel_seconds(km: float,tonnes: float,thrust: float) -> float:
	if thrust<=0.0 or tonnes<=0.0 or km<=0.0:
		return 0.0
	return 2.0*sqrt(km*1000.0*tonnes/thrust)


static func required_thrust(job: Dictionary,mass: float) -> float:
	return mass*4.0*job.km*1000.0/pow(job.days*86400.0,2)


# At a fraction of the route, v² = 2 a d from the nearer end.
static func speed_fraction(progress: float) -> float:
	return sqrt(2.0*maxf(0.0,minf(progress,1.0-progress)))


static func flight_at(km: float,tonnes: float,thrust: float,progress: float) -> Dictionary:
	var seconds := travel_seconds(km,tonnes,thrust)
	if not seconds:
		return {}
	var fraction := speed_fraction(progress)
	var elapsed := seconds*(fraction/2.0 if progress<=0.5 else 1.0-fraction/2.0)
	return {"seconds":elapsed,"speed":fraction*2.0*km/seconds}


static func distance(km: float) -> String:
	return "%.1fM km" % (km/1e6)


static func deadline(job: Dictionary) -> String:
	return "%d weeks" % (job.days/7.0) if job.days%7==0 else "%d days" % job.days


# Use the same rounding at the right edge of the graph and in the
# checklist so a late arrival cannot display as a pass.
static func travel_hours(seconds: float) -> int:
	return ceili(seconds/3600.0-1e-9)


static func duration(hours: int) -> String:
	var units := PackedStringArray()
	if hours>=168:
		units.append("%dw" % floori(hours/168.0))
	if hours%168>=24:
		units.append("%dd" % floori(hours%168/24.0))
	if hours%24 or not units:
		units.append("%dh" % (hours%24))
	return " ".join(units)


static func trim_percent(balance: float) -> float:
	return ceilf(((1.0-balance)*100.0-0.00001)*100.0)/100.0


static func _row(title: String,target: String,value: String,ok,detail: String,compact := "") -> Dictionary:
	return {"title":title,"target":target,"value":value,"ok":ok,"detail":detail,
		"compact":compact if compact else "%s / %s" % [value,target]}


# The board, editor previews and test report use the same thresholds.
# A null result means the check needs a clear layout or a completed trial.
static func check(key: String,s: Ship,trial := {}) -> Dictionary:
	var job: Dictionary = JOBS[key]
	var measured := not trial.is_empty()
	var draft := not s.conflicts.is_empty()
	var aboard: int = trial.crew if measured else s.crew
	var needed := maxi(aboard,job.people)
	var payload: float = (trial.freight if measured else s.freight)*Ship.PAYLOAD_T
	var support: float = trial.support if measured else s.breathing
	var air: float = trial.air if measured else s.air
	var mass: float = trial.mass if measured else s.mass
	var thrust: float = trial.minimum if measured else s.thrust
	var required := required_thrust(job,mass)
	var seconds := travel_seconds(job.km,mass,thrust)
	var hours := travel_hours(seconds)
	# Estimate at the live rate or the mean rate from the one-minute trial.
	# Round only the displayed ETA, never the time used by the fuel meter.
	var kg_per_hour: float = trial.fuel_kg*60.0 if measured else s.fuel_kg_per_hour()
	var fuel_kg = kg_per_hour*seconds/3600.0 if seconds>0 and not draft else null
	var people_left: int = job.people-aboard
	var note := "All %d people aboard count toward life support." % aboard
	if people_left>0:
		note = "Need %d more aboard. Quarters hold two people each." % people_left
	var rows := [_row("People aboard","≥ %d" % job.people,str(aboard),people_left<=0,note,
		"%d   /   need %d" % [aboard,job.people])]
	if job.tonnes:
		var loaded: bool = payload+0.00001>=job.tonnes
		note = "Payload excludes the mass of the containers." if loaded else "Load %.2f t more. A full pod carries %.1f t." % [job.tonnes-payload,Ship.PAYLOAD_T]
		rows.append(_row("Net cargo","≥ %.0f t" % job.tonnes,"%.2f t" % payload,loaded,note,
		"%.2f t   /   need %.0f t" % [payload,job.tonnes]))
	var manifest_rows := rows.size()
	# Round margins against the ship so a miss can't read as an exact pass.
	var capacity := floorf((support+0.00001)*10)/10.0
	note = "Scrubbers cover the full passenger and crew load." if capacity>=needed else "Air for %.1f of %d. Check scrubber settings and power." % [capacity,needed]
	rows.append(_row("Scrubber capacity","≥ %d people" % needed,"%.1f people" % capacity,
		capacity>=needed,note,"%.1f   /   need %d" % [capacity,needed]))
	var reserve := floorf(air*10)/10.0
	note = "Keep air at or above 90% throughout the test." if air>=90 else "Air is %.1f points low. Check supply and refill the reserve." % (90-reserve)
	rows.append(_row("Cabin air","≥ 90%","%.1f%%" % reserve,air>=90.0,note,"%.1f%%   /   min 90%%" % reserve))
	if job.has("trim"):
		var worst := trim_percent(trial.trim if measured else s.balance)
		var level: bool = worst<=job.trim
		note = "Steering stays within the cargo limit." if level else "Over by %.2f points. Check pitch, yaw and roll in Balance." % (worst-job.trim)
		rows.append(_row("Trim loss","≤ %.0f%%" % job.trim,"%.2f%%" % worst,level,note,
			"%.2f%%   /   max %.0f%%" % [worst,job.trim]))
	if key=="rescue":
		var drill := _row("D02 aft breach","All safe + air","Test at dock",null,
			"Check that everyone stays sealed in with working air after D02 aft vents.","All safe + air")
		if measured:
			var report: Dictionary = trial.breach
			var safe: bool = report.exposed==0 and report.breathing+0.00001>=aboard
			var result := "Safe" if safe else "Air for %.1f" % (floorf(report.breathing*10)/10.0)
			note = "All occupied quarters retain pressure and air." if safe else "Air for %.1f of %d after the breach. See the D02 drill." % [floorf(report.breathing*10)/10.0,aboard]
			if report.exposed:
				result = "%d exposed" % report.exposed
				note = "%d people lose pressure. Inspect the D02 drill." % report.exposed
			elif report.breathing<=0 and not safe:
				result = "No air supply"
				note = "No scrubbers work after the breach. See the D02 drill."
			drill = _row("D02 aft breach","All safe + air",result,safe,note,result)
		rows.append(drill)
	var eta := duration(hours) if hours>0 else "No thrust"
	var spare: int = job.days*24-hours
	var timely := hours>0 and spare>=0
	if hours==0:
		note = "Need %.2f kN forward at %.1f t." % [required,mass]
		if measured and trial.initial>0:
			eta = "Lost thrust"
			note = "Lost forward thrust. Sustain %.2f kN to meet the deadline." % required
	elif not timely:
		note = "%s late. Need %.2f kN more at %.1f t." % [duration(-spare),ceilf((required-thrust)*100)/100.0,mass]
	else:
		note = "%s early at %.2f kN." % [duration(spare),thrust] if spare else "On time with less than one hour to spare."
	rows.append(_row("Travel time","≤ "+deadline(job),eta,timely,note,"%s / ≤ %s" % [eta,duration(job.days*24)]))
	if measured:
		var steady: bool = trial.first_trip.is_empty()
		note = "No new cutout during the 60s test." if steady else trial.first_trip
		rows.append(_row("New cutouts","None","None" if steady else "Tripped",steady,note,"None" if steady else "Tripped"))
	else:
		rows.append(_row("New cutouts","None","Test at dock",null,
			"Run Check mission to test heat and protective switches for 60 seconds.","None allowed"))
	if draft:
		for i in range(manifest_rows,rows.size()):
			rows[i].value = "Draft"
			rows[i].compact = rows[i].target
			rows[i].detail = "Clear layout conflicts to evaluate this requirement."
			rows[i].ok = null
	var failed := rows.filter(func(row): return row.ok==false).size()
	return {"rows":rows,"measured":measured,"draft":draft,"failed":failed,"required":required,"thrust":thrust,
		"fuel_kg":fuel_kg,"passed":measured and not draft and failed==0}
