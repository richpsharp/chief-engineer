extends RefCounted
## Reassign a controller's existing budget. Each request is measured at
## the common source, before the losses specific to its outgoing line.
const Sockets = preload("res://scripts/yard/sockets.gd")
const JACKS = Sockets.JACKS

var groups := {}


static func valid(panel: Dictionary) -> bool:
	if panel.get("allocation","limits") not in ["limits","priority","shares"]:
		return false
	var order = panel.get("priority",JACKS)
	var weights = panel.get("weights",{})
	if not order is Array or order.size()!=JACKS.size() or not weights is Dictionary:
		return false
	for jack in JACKS:
		if jack not in order:
			return false
	for jack in weights:
		if jack not in JACKS or not weights[jack] is int or weights[jack]<1 or weights[jack]>9:
			return false
	return true


# The same load can draw from two sources, even via another mixer.
# Keep each upstream path separate. Only sibling jacks compete.
func add(parts: Dictionary,legs: Array,target: Dictionary,metric: String,ask: float) -> void:
	if ask<=0:
		return
	var path := []
	for i in range(legs.size()-1,-1,-1):
		var leg: Dictionary = legs[i]
		path.append(leg.box)
		path.append(leg.port)
		var panel: Dictionary = parts[leg.box].get("panel",{})
		if panel.get("allocation","limits")=="limits":
			continue
		if not groups.has(path):
			groups[path.duplicate()] = {"panel":panel,"channels":{}}
		var channels: Dictionary = groups[path].channels
		var channel: Dictionary = channels.get_or_add(leg.jack,{"ask":0.0,"entries":[]})
		channel.ask += ask
		channel.entries.append({"target":target,"metric":metric,"ask":ask})


func apply() -> void:
	# First decide what reaches each subtree, then let its own controller
	# divide just that amount among its children.
	var paths := groups.keys()
	paths.sort_custom(func(a,b): return a.size()<b.size())
	for path in paths:
		var group: Dictionary = groups[path]
		if group.channels.size()>1:
			_divide(group.panel,group.channels)


func _divide(panel: Dictionary,channels: Dictionary) -> void:
	var remaining := 0.0
	for c in channels.values():
		c.before = 0.0
		for entry in c.entries:
			c.before += entry.target[entry.metric]
		remaining += c.before
		c.grant = 0.0
	if panel.allocation=="priority":
		for jack in panel.get("priority",JACKS):
			if jack in channels:
				var c: Dictionary = channels[jack]
				c.grant = minf(c.ask,remaining)
				remaining -= c.grant
	else:
		# Give spare shares to unsatisfied jacks. Each pass either spends
		# the budget or satisfies at least one more jack.
		var weights: Dictionary = panel.get("weights",{})
		var open := channels.keys()
		for pass_index in channels.size():
			if not open or remaining<=0:
				break
			var total := 0
			for jack in open:
				total += weights.get(jack,1)
			var portion := remaining/total
			for jack in open.duplicate():
				var c: Dictionary = channels[jack]
				var amount := minf(c.ask-c.grant,portion*weights.get(jack,1))
				c.grant += amount
				remaining -= amount
				if c.grant>=c.ask:
					open.erase(jack)
	# Preserve each subtree's existing service when possible. Cut grants
	# proportionally, or divide extra capacity by the unserved requests.
	for c in channels.values():
		if c.grant==c.before:
			continue
		for entry in c.entries:
			var value: float = entry.target[entry.metric]
			if c.grant<c.before:
				value *= c.grant/c.before
			elif c.ask>c.before:
				value += (entry.ask-value)*(c.grant-c.before)/(c.ask-c.before)
			entry.target[entry.metric] = clampf(value,0.0,entry.ask)
