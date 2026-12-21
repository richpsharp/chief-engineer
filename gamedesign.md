# Chief Engineer — running design notes

The chief engineer’s job is to keep a ship safe, make it perform well and use its resources efficiently. She wants to explore. Her career grows through what she learns to make a ship do.

## Morrow · Equipment inspector schematic

**Keep for playtesting** — Give machines stable grid positions and give cables finer tracks between them. Try angled exits and well-separated crossings before moving neighbouring equipment. Keep the physical ship and its routing independent of the drawing.

The [routing rules and next playable check](docs/schematic-routing.md) record the decision. In the [interactive Pump 12 study](docs/pump-routing.html), one additional bridge shortened the schematic run by 21% while preserving all 24 machine positions and 29 other cable paths. The compact inspector still needs an in-game trial.

## 2026-12-17 — Outfitting a ship for a mission

**Current focus** — Test [mission requirements in the editor](#mission-requirements-in-the-editor) using the existing refit. Travel, payment and career progression remain open.

### What the playtest showed

Building a reactor from parts and connecting them directly on the [2D deck plan](README.md#build-a-reactor-on-the-decks) was fun in the first playtest. Earlier experiments felt like solving a block puzzle when there was one obvious way to connect everything. Keep the freedom to move equipment, repurpose space and try an improvised arrangement.

We still need to find out whether a layout is interesting to operate and repair once it works.

### Mission idea

Start with a particular ship and a job it needs to do. The mission describes what the ship must deliver and what conditions to expect. The engineer decides how to outfit it and how to keep all the necessary systems supplied throughout the trip.

| Possible mission | Engineering decision to explore |
| --- | --- |
| Cargo haul | How much freight can I carry and still have the thrust and cooling to make the trip? Is a spare pump worth giving up a freight pod? |
| Passenger run | How many people can I safely carry? Can I keep the air circulating while a generator is down for maintenance? |
| Defense patrol | Can the ship maneuver and power its defenses at the same time? What happens if damage cuts a shared supply line? |

**Before departure**, inspect the ship, choose equipment, place it, connect it and test it under expected loads. Decide what needs a backup, what can run at reduced capacity and what can be cannibalized in an emergency.

**Underway**, expect routine maintenance, part failures and damage. The engineer has to diagnose the problem, decide which systems take priority and keep the ship working while repairs happen. The layout built in the yard determines which options are available in flight.

For example, two generators might both depend on the same cooling pump. Taking that pump offline for service could cost the ship both power sources. A separate cooling loop, a temporary bypass or a planned stretch at reduced power could each be a reasonable response.

### Pay and career — open questions

Payment could depend on the mission and how much the engineer puts into it. Earnings could fund parts, tools and improvements to her own ship, opening up jobs and places she couldn't reach before.

- What counts as the engineer's contribution? Equipment and materials supplied, work performed, risk taken on, or useful capacity delivered?
- Who pays for the refit and who keeps the equipment afterward?
- How do we reward an inexpensive, reliable fix? Paying more for installing more hardware could make a clever repair less worthwhile.

### Mechanics experiment to consider next

**Hypothesis** — A foreseeable maintenance outage could make the player reconsider a working design.

Try the same loaded ship twice. Take a pump offline for service during a sustained burn, then let the player refit and repeat the run. Watch whether they anticipate which systems will be affected, change the layout or operating plan, and find more than one way through the outage. The existing yard can test this before we build a mission or payment system.

## 2026-12-17 — Space, routing and failure

**Player feedback** — Balancing the ship and trading off run lengths made placement interesting. Cutting holes and putting radiators outside felt too easy to justify. Explore more consequences of layout before adding more complex machines.

**Current experiment** — Link the side elevation and a top-down plan of one deck. Keep continuous placement. The same machinery should be selectable and movable in either drawing. Measure the actual cable and pipe runs along the ship, across the beam and between decks. Does seeing the hidden distance change where the player puts equipment or cuts a passage?

### Ideas for later

| Design choice | Possible consequences |
| --- | --- |
| Use the original service shaft | Protected routing, limited space and a potentially long detour. |
| Make an open cut | A short run could also let a fire spread between compartments. |
| Fit a sealed penetration | Preserve isolation at the cost of usable space on both decks. |
| Install a service trunk | Carry many lines efficiently. A single hit could knock out primary and backup supplies together. |
| Mount a radiator outside | Better heat rejection, but a hull penetration, possible EVA repairs, debris or weapon damage and competition for armor, sensor, thruster and docking space. |

Try retracting exposed fins during a burn if they sit in a thruster plume. A courier might sprint and coast to cool off. A loaded tug might trade peak cooling for a protected loop that can run continuously.

Give empty space a job. Distinguish the machine's footprint from access for a mechanic, clearance to pull out a rotor and room to extend or vent equipment. Let the player install a generator where a pump has to come out first to service it. Consider machines that span decks and routes that must detour around obstructions.

**Failure trials** — Let the player take a compartment, machine or trunk offline on a copy of the ship. Two generators sharing one cooling pump are vulnerable to the same outage. Can the player spot that, then decide whether to separate the loops, prepare a bypass or plan a low-power maintenance window?

Watch for a player deliberately choosing a longer route, leaving room to work or fitting a protected radiator because they can explain the benefit. These are ideas to test, with no commitment yet to specific costs or penalties.

## 2026-12-17 — Choosing a service route

**Hypothesis** — Reserving room to reach a new hatch on both decks gives the player a reason to keep a longer run. Comparing what a line delivers with what the ship actually gains may also change which line the player chooses to shorten.

**Playable in Open Yard** — Set bends on the plan and choose each deck crossing independently. An existing shaft or opening uses no additional floor space. Cutting a new hatch reserves a 2 × 2 m square above and below the plate until it is patched. Several lines can share a hatch. Automatic lines may use a new shortcut too. The editor previews the whole ship before installation.

**Observed before tray limits** — On the original Morrow, injector 18 reached chamber 10 in 30.8 m through the lift or 27.8 m through the existing opening. One possible new hatch cut that to 14.5 m. Transmission rose from 80.0% to 88.4% compared with the existing opening, but the field coil still limited the reactor. The following trial also predates crowding losses.

**Full-power trial** — Move field coil 19 straight down to D04 on the original ship. Start cold and run for 60 seconds at full throttle. The longer field lead through the lift limits peak power enough that the drive stays online. The shorter lead allows more power into a drive with a worn cooling pump.

| Field lead | Length | Initial thrust | Mean thrust | Drive trip |
| --- | ---: | ---: | ---: | --- |
| Lift shaft | 23.2 m | 12.65 kN | 12.65 kN | None in 60 s |
| New hatch near the coil | 14.7 m | 14.09 kN | 9.63 kN | 41.1 s |

This is specific to that refit and throttle setting. A player could also keep the shorter lead, throttle back or overhaul the pump. The test shows why the preview and a sustained trial answer different questions.

**Watch in play** — Does the player keep a longer run to save space for a fitting, share an opening, or relocate equipment to avoid the cut? Do they notice when the shorter line produces no more usable power?

## 2026-12-17 — Crowded trays

**Player feedback** — If the pipe can go under everything, why would an engineer ever add a bend?

**Hypothesis** — When nearby parallel runs compete for space, it can be worth adding length to improve several lines at once. Allowing overfill leaves a choice between living with the restriction, routing around it and making another penetration.

**Playable rule** — Each coolant pipe needs two slots. Power cables and reactor leads each need one. A tray holds five slots, a lift crossing six and a hatch three. Lines in the same metre of tray width share only the length they run alongside each other. Crossing at right angles or using another deck avoids the restriction. A short overfilled span is less costly than a long one. A crowded crossing counts for the height between decks.

For tuning, multiply each crowded length in metres by the slots over capacity and add these values along the route. At a total of five, transmission drops by 10% relative to the same length in clear space. The loss approaches 20% as crowding increases. These are gameplay values. The automatic router still chooses by distance. Isolating a pump leaves its pipe in place, and automatic loads changing pumps can crowd the backup route.

**Observed on Morrow** — Three coolant pipes share 2.2 m of tray near Pump 09, using six of five slots. Change only the Chamber 10 → Pump 09 pipe. Start each trial cold at full throttle.

| Route | Length | Transmission | Crowded lines | Drive trip |
| --- | ---: | ---: | ---: | ---: |
| Original | 18.2 m | 69.7% | 3 | 36.2 s |
| Turn earlier within the same length | 18.2 m | 74.3% | 0 | 38.6 s |
| Small detour | 20.1 m | 72.4% | 0 | 38.5 s |
| Wide detour | 24.6 m | 68.1% | 0 | 38.3 s |

The wide detour makes the chamber pipe less efficient while improving the drive's cooling. None of the routes alone fixes the thermal trip. [The preview shows the small detour](docs/morrow-bend.png).

**Playtest question** — Can the player tell which neighbour benefits from moving a line? Watch for a player accepting amber or red when the detour would cost more, or leaving space in a shaft for a pump outage. Keep this experiment for playtesting. If clearing every red mark becomes routine, try a failure in a shared shaft before stacking additional proximity penalties on the same runs.

## 2026-12-17 — Moving one line in a bundle

**Player feedback** — A tray marked 12/5 was overwhelming. It was difficult to identify a line and work out how to move it. The refit had five coolant pipes and two power cables in that tray. The old inspector showed five rows at once, leaving both power cables on the next page.

**Hypothesis** — Seeing the line count separately from slot use, tracing one connection on hover and dragging a straight section should let the player work on an individual service without memorising the whole layout.

**Experiment** — Keep the split drawing to find a problem. Pick a line from the tray list to isolate it in an enlarged plan. A sideways drag inserts or moves the elbows. The dashed path shows where the line was. Compare the busiest stretch on the new run with the space left in the original tray. Return to the same view after the edit.

**Observation** — In a copy of the crowded D03 refit, moving one pickup's coolant line left ten slots in use at the old tray. The moved pipe now occupied two slots on its own. The two readings answer different questions. A separate twelve-cable test verified that moving one cable can leave the other eleven paths unchanged.

**Watch in play** — Can the player identify a particular cable, move it and tell what still needs work at the original tray? Keep the direct drag for playtesting. Whether automatically enlarging the plan makes it harder to stay oriented remains open.

## 2026-12-17 — Sharing hardware on two tray levels

**Player feedback** — A bend needs a purpose if a line can pass under every machine. The player wanted to snap to existing trays and questioned whether crossing another line should require a trip to a neighbouring deck.

**Hypothesis** — Cabinets that obstruct the route give bends a purpose. Sharing real brackets gives the player a reason to look at the ship's existing layout before adding a parallel run. A local crossing should leave a choice between a fitting, a different height and a detour.

**Experiment** — Machinery blocks floor and ceiling. Each service chooses one height per deck. Each height has five slots with the same one-metre clearance rule. Exact overlaps reuse hardware. Close, unaligned runs still compete for clearance while needing separate supports. The last line off a span takes the brackets away. Snap uses real spans on the selected level and can be switched off.

A metre of tray costs 8 kg including its supports. A same-height crossing adds one 25 kg insulated bridge per pair of crossing trays, regardless of how many lines use them. A tee, an elbow or passing at different heights needs no bridge. The model puts this mass where it is installed. It changes trim and acceleration. These weights are tuning values. The bridge is a local fitting with no extra cable length in this experiment.

**Observed in the simulation** — The two edits below can be previewed independently. Acceleration changes assume equal thrust so the effect of the added hardware is visible separately from transmission and trim.

| Edit | Line length | Transmission | Support mass | Acceleration |
| --- | ---: | ---: | ---: | ---: |
| [Snap Pump 09's cable to the drive's tray](docs/morrow-tray-snap.png) on a copy of the saved refit | 14.3 → 15.2 m | 93.3 → 92.9% | −46.2 kg | +0.04% |
| [Lift Chamber 10's coolant pipe to the ceiling](docs/morrow-tray-height.png) on stock Morrow | 18.2 → 17.8 m | 72.4 → 74.8% | +81.8 kg | −0.08% |

The power cables already competed for slots. Aligning them saved brackets without changing that pressure. Moving the chamber pipe left four of five floor slots in use, down from six. The shorter connection and separate capacity both helped transmission.

**Watch in play** — Does the player seek an existing tray before opening a new run? Do they sometimes keep a bridge to avoid a detour? Keep the clearance rule and reversible snap for playtesting. The small acceleration differences may make mass easy to ignore on a tug of this size. If so, test an outfitting job with a gross mass or payload target before adding more routing penalties. A blanket crossing ban risks turning routine repairs into repeated deck changes.

## 2026-12-17 — Reading tray branches and bridges

**Player feedback** — A T on D03 looked like an unknown number of cooling pipes merging. The tray view used the same teal for several services, and its highlighted edges looked like additional pipes.

**What is installed** — Four reactor leads turn toward Chamber 10 at the T to the right of the 3/3 opening. The power cable between Pump 12 and Pickup 20 continues straight. The nearby opening carries one coolant pipe and one reactor lead, using all three slots. No services mix at the T. A line can share a pump with another pipe, but the connection is at the pump.

**Hypothesis** — A player should be able to count independent lines, trace one to its equipment and predict which line would benefit from moving to the ceiling.

[Compare both views on the same refit](docs/morrow-tray-views.png). **Counts** labels exact overlaps. **Strands** separates parallel lines on screen and keeps each stroke continuous through the branch. Both use service colors. A fraction measures occupied slots in a clearance area, which may include nearby brackets. Clicking a T lists all its runs. Picking one arm lists the lines sharing that stretch.

**Bridge rule** — Only a through line on each axis creates a bridge. Two opposing endpoints at an opening can resemble a cross. Tracing the actual paths removed one such false bridge on D04. At an angled crossing the tray closest to the fore–aft axis goes over. For square runs the horizontal tray goes over the vertical one. One bridge still weighs 25 kg. The upper lines each incur a loss equivalent to two changes of level plus 0.5 m for the bends. On D03 this is 8.56 m of equivalent loss, compared with 8.06 m up and back. This tuning replaces the earlier mass-only rule. The [bridge inspector](docs/morrow-bridge.png) shows the marginal loss from just this fitting with other conditions held constant.

**Observation** — In the external radiator trial, the injector crossed two floor trays. Moving its D03 run to the ceiling improved average thrust from 16.87 to 17.85 kN. A shorter route through a new hatch reached 18.00 kN. Those results measure this layout and load.

**Watch in play** — Compare how often players count slots as lines, follow a wrong turn or mistake a shared tray for a fluid junction. Keep both views for comparison. Counts has less clutter at ship scale. Strands shows which leads turn at this T, but close strokes can be hard to separate in large bundles. Check whether charging only the horizontal tray makes orientation dictate the design too often.

## Fixed ports on equipment

**Hypothesis** — If a line always lands on the same physical fitting, a player can predict when turning a machine will shorten one run and complicate another. The useful test is whether a player inspects neighbouring services before committing to a layout.

In the [deck plan](docs/morrow-ports.png), Chamber 10 takes fuel low on one side and sends plasma out high on the other. Its field lead and coolant outlet occupy opposite ends. The [elevation](docs/morrow-inlet.png) shows why the fuel inlet stays underneath through a half turn. A pickup has plasma in and power out at opposite ends. A pump has separate hot and radiator connections. The arrows show flow. The same geometry governs hand routes and automatic connections.

For this experiment a shared port acts as a manifold. Two pickups can use the same plasma outlet. Each has a separate line, route and loss. Sharing a tray or crossing another line does not connect them. There is no extra capacity limit per fitting yet. A half turn is free and reversible. The hull can block a port. Turning or moving a machine can restore its pinned connection.

**Dock observations** — Turning Chamber 10 on the original fit added 2.9 m across its attached runs and reduced their bridge count from five to three. The reactor limit fell from 55.5 to 53.7 kW. Moving the injector lead alone to the lift took its run from 27.2 to 33.7 m and its transmission from 67.7% to 76.7% by avoiding three bridges. In a separate loaded refit, turning an exterior radiator to face the pump reduced the peak from 59.8 to 50.5 °C at the same 18 kN average over 60 seconds. These are results for those arrangements.

**Next playtest** — Keep fixed ports and whole-unit turns for now. Watch whether a player can anticipate which run will change, recognise a blocked port and explain why one orientation wins. If the usual strategy is to press Q twice on every machine and compare numbers, try showing both port positions before a turn. The tests establish the mechanical tradeoff. Whether the choice is enjoyable is still open.

**Later** — An engineer could take a component to a workbench and relocate one fitting while leaving the others alone. Revisit this after testing how often a wrong-facing port produces an interesting refit and how often it just prevents an otherwise workable design.

## One line per port

**Design question** — Will the player deliberately choose which loads should share a run, where the split belongs and which loads deserve a dedicated connection?

This experiment replaces the shared-port rule above. A new machine waits for the player to choose its supply, cooling and reactor connections. Routing still finds paths between chosen endpoints. Every physical jack takes one line. A [junction box](docs/morrow-junction.png) distributes power from one trunk to as many as three outlets. The same arrangement covers plasma. Matching fittings collect hot coolant, pump outlets, injector feeds or field leads. The direction of the arrows matters. A T in the tray drawing is only a route shared by independent lines.

**Placement** — Click a filled port to [split its line](docs/morrow-split.png). Preview the shared trunk and the existing branch together. The old branch gets B. The other two jacks are available individually. The player can also fit loose hardware from stores. More fittings can be connected in sequence. Closing or removing a fitting cuts the loads behind it, and a branch cannot feed back into itself.

**First tuning** — A fitting occupies deck space and adds 320 kg. Each path passes 98% through the fitting before accounting for lengths, bridges and crowding. A trunk occupies tray and shaft space once. Its loads still share the same source budget. There is no separate cable rating or overload simulation yet.

**Bench results** — In one drive cable preview the section grew from 9.0 m to 12.8 m. Avoiding one bridge outweighed the fitting loss by just 0.1 percentage point. On the original loaded tug the full-throttle trial tripped the drive at 54.3 seconds. Moving the chamber to a free port on the second coolant manifold sustained the minute. A third pickup raised initial thrust but also brought the trip back. With an external radiator, a pump overhaul, a trim change, another pickup and a shorter fuel crossing, exchanging the chamber and pickup between manifolds reduced the peak from about 98 °C to 68 °C at the same 18 kN.

**Playtest** — Keep the restriction for a trial. Watch whether the player can trace a failed trunk, reserve a port for later and compare a shared run with separate supplies. If every expansion turns into the same sequence of clicks, revisit the number of jacks or how a fitting is inserted. The tests cover the machinery. Whether the extra decisions are enjoyable remains open.

**Later decision on line ratings** — Try doubling a cable's capacity for four times the cost as a candidate curve. Compare a heavy shared trunk and short local runs with several lighter, longer runs. A higher rating might improve efficiency enough to justify the cost on a short run. For coolant, a larger pipe might be the only effective way to cool a particular machine in tight quarters. Consider aggregate load on a shared segment, overload behaviour, warning signs, isolation and failure consequences together. Leave prices, capacities and failure thresholds open until branching has been playtested.

## Passive fittings and distribution controllers

**Hypothesis** — A player might accept more space, mass and a small transfer loss to keep essential loads running during a fault. With coolant, the placement question is also which machine gets the straight path.

**Playable rule** — This replaces the uniform 320 kg fitting above. A [passive fitting](docs/morrow-passive.png) occupies 0.85 × 0.85 m and weighs 18 kg. Power and field splices add no local penalty. A coolant, fuel or plasma cross loses 3% along the straight bore and 10% through either turn. A [controller](docs/morrow-distribution.png) occupies 1.70 × 1.59 m, weighs 180 kg and loses 2% on each path. These are prototype tuning values. The model still accounts for distance, bridges and crowded runs separately. Each family has a matching replacement with the same jacks. The [split preview](docs/morrow-fitting-choice.png) lets the player compare them before placing either.

**What the extra space buys** — Each controller meters three branches and lets the engineer reduce their requests or shut them individually. With the optional power guard armed, the nearest protected panel opens the affected branch at 90 °C and records the hot load until reset. A pump and thruster downstream of a passive splice both lose power when that thruster overheats. In the same test with a second armed panel at the split, the pump kept running. Coolant controllers leave shutdown to the engineer. Cutting cooling in response to a high temperature would compound the problem.

**Observed on Morrow** — Cold start, original freight and crew, full throttle, 60 seconds. Each row starts from the same fit with the changes shown.

| Setup | First interruption | Mean thrust |
| --- | --- | --- |
| Original fit with smaller controllers | Drive cutout at 56.9 s | 11.77 kN |
| [Arm power panel 23](docs/morrow-guard.png) | Guard opened B at 47.9 s | 9.90 kN |
| Arm panel 23 and limit B to 50% | None | 8.91 kN |
| Replace manifold 24 with a cross, drive on B | Drive cutout at 56.3 s | 11.64 kN |
| Same cross, exchange drive and chamber ports | Drive cutout at 52.3 s | 10.81 kN |
| Move chamber cooling to manifold 25 | None | 12.39 kN |

The port exchange changes both the losses inside the cross and the pipe runs. The smaller controller footprint also changes some routes relative to the previous prototype. The guard gives up thrust to avoid the machine's own latched cutout. Changing the cooling layout can avoid both interruptions.

**Keep for playtesting** — Watch whether players can predict which loads go dark together, reserve B for a particular load and choose where individual control is worth the space. A risk is that players always replace power panels with splices because the tow rewards mean thrust and puts no price on recovery time. Test that before tuning costs. Purchase prices, cable ratings and overload behaviour remain open.

## Bulkheads and isolation

**Hypothesis** — Being able to breach any compartment while refitting will give the engineer a reason to trade a short cable run for a sealable hatch, separate redundant equipment, or put a partition between machinery and quarters.

**Playable rule** — Morrow starts with a fixed transverse bulkhead on each deck. The engineer can add a [full-width partition](docs/morrow-partition.png) with a hatch for 150 kg. Both tray heights must pass through an opening. A line through a crew hatch prevents closure even when switched off. A sealed transit, or a collar on a hatch cut between decks, adds 20 kg. The path still pays for distance, bridges and shared trays. The lift and factory deck passages have permanent seals.

**Observed on the original fit** — In the [D03 aft breach](docs/morrow-breach.png), the drive cable holds the hatch open. Both compartments vent and both pumps stop. Moving that cable through [sealed transit 1](docs/morrow-isolated.png) confines the loss to the drive compartment and keeps both pumps powered. The run grows from 9.3 to 13.7 m and transmission improves from 91.8% to 93.6% because the new route avoids a bridge.

**Observed on an imported refit** — The importer places walls in clear spaces and, where possible, aligns the D03 hatch with an existing power cable to give the test a starting fault. In this layout the forward compartment housed all six crew. Sealing the crossing protected all six people and kept both pumps online, at the cost of a longer power run (29.1 to 34.6 m) and lower transfer (84.2% to 75.9%).

**Scope** — The test takes an immediate snapshot on a copy. Cabin machines in vacuum shut down. Passive fittings, pipes, wires and exterior gear survive. Crew exposure uses occupied berths. Access assumes a path from the lift through pressurized rooms on that deck. Pressure changes over time and individual crew movement remain open.

**Playtest** — Watch whether players can identify the cable holding a hatch open and predict which equipment will still have power. Then try a different breach. Does that prompt a new partition, a reroute or a change in equipment placement? If the same transit always wins, look at the cost of adding penetrations and the value of a short temporary run before adding more room types.

## Editing an unfinished layout

**Player request** — Place the equipment where it should end up, even if the old installation is still in the way. Clear the conflicts later.

**Hypothesis** — Planning the final positions first will make it easier to swap equipment and reorganize a crowded deck. A useful test is whether the player can exchange two machines without finding a spare mounting spot or disconnecting their lines.

**Playable rule** — The first conflicting placement pauses the clock. A [review list](docs/morrow-conflicts.png) locates each problem and lets the player pick either part in a stack. The list can stay hidden during the refit. Solve conflicts in any order. Drafts survive saving, undo and redo. Resume, dock trials and isolation tests require a clear layout. An unpowered machine, a crowded tray or a line holding a hatch open is still a legitimate engineering decision.

**Routing** — The [detour review](docs/morrow-detour.png) compares the original span with the proposed path. Accept it, reroute the line or move the obstruction. Fixed bends can stay [inside a proposed footprint](docs/morrow-draft-route.png) until the obstruction or the bend moves. A provisional route is a drawing for editing. Its readings cannot establish performance. Moving a partition carries its ports and their pinned bends with it.

**Observed** — A freight pod over a generator lead proposed a change from 16.7 to 19.6 m and from 92.3% to 91.1% transfer. Moving it clear restored the original lead. In a separate test, moving the chamber hidden beneath a freight pod resolved the stack while leaving the pod in place.

**Keep for playtesting** — Watch whether the conflict list makes it easy to return to a half-finished refit. If one move across a busy tray leaves too many individual detours to approve, test a grouped comparison showing the biggest losses and any newly blocked hatches. Keep the choice of route for each line available.

## Moving an assembly

**Hypothesis** — If a box can move a whole subsystem in one edit, an engineer can compare locations by their run lengths and clearance without first dismantling the machinery. Try moving a reactor and watch which connections the player expects to follow.

**Playable rule** — [Box select](docs/morrow-box.png) picks parts by centre in either drawing. Shift adds to the selection across decks. [Include reactor](docs/morrow-selection.png) follows fuel, field and plasma lines through the fittings. It stops at the connections to power and cooling. The player can add the pumps or leave individual parts behind.

**Routing** — Keep the same ports and move internal hand-placed bends and tray heights with the parts. **Keep bends** also saves clear automatic bends as editable pins when the route would change. Openings belong to the hull. Reuse them where possible and show changes to the paths, length and conflicts in the [move preview](docs/morrow-group-preview.png). The player can place an unfinished layout or undo the move in one step.

**Observed** — A refit spanning D02–D04 had ten reactor parts, nine internal lines and two outside connections. Moving it up or down a deck preserved every connection. Four internal paths changed going up and seven going down. Both moves left conflicts for review.

**Group turns** — A [four-part reactor](docs/morrow-group-turn.png) turned 90° and moved from D03 to D04 with the same three internal paths. The stock reactor’s pickups sit 20.2 m apart along D03. A quarter turn would put them across a 14.0 m beam. The preview explains the limit and a second press tries 180° in one edit. Watch whether the shared pivot in plan helps players predict where parts on other decks will land.

**Keep for playtesting** — Watch whether the player can spot a missing fitting on another deck and predict which runs will change before committing. The automatic pins may add work during the next reroute. Compare how often players choose to keep them or release them.

## Mission selection and dock qualification

**Hypothesis** — Giving the same tug different jobs will change which systems the player chooses to rework. Watch whether the second job prompts a change in layout or supply, and whether the player can spot that need from the board.

**Playable rule** — The [mission board](docs/morrow-missions.png) compares four contracts with the ship as fitted. Changing jobs preserves the work. The [requirements](README.md#choose-a-mission) describe the load, destination, deadline and safety checks. They leave the equipment and routing to the engineer. People are counted by occupied berths, including crew. Freight excludes the pod itself.

**Timing** — Use the existing 60-second dock trial at the selected throttle. Divide minimum forward thrust in kN by gross mass in tonnes to get acceleration in m/s². For a route of d metres with equal acceleration and braking halves, estimated time is 2 × √(d / acceleration) seconds. A stopped or reversed drive cannot make the deadline. The estimate assumes the ship can sustain the trial minimum for the trip. The trial only tests heat, power and air over one minute. The board’s initial estimate uses current thrust and can be optimistic.

**Observed on the original fit** — Adding quarters for four more people filled ten berths while the two scrubbers supported nine. After increasing scrubber output, the ferry [qualified at 13 days and 3 hours](docs/morrow-qualification.png) on the longer route. The flight estimate rounds up to the hour to make a narrow miss visible.

**Failure test** — During the [D02 aft drill](docs/morrow-mission-drill.png), both scrubbers lost power even though neither was in the vented compartment. Moving the supply outside the breach zone allowed eight people to pass the drill. This tests immediate isolation on a separate copy. It leaves the question of prolonged operation with a compromised ship for a later experiment.

**Keep for playtesting** — Each job has at least one passing refit. Try two jobs in succession without restoring the original fit. If one general-purpose layout routinely qualifies for all four, test a berth mass limit or a tighter arrival window before adding more equipment. If qualification is hard to interpret, check whether the player noticed the difference between the live estimate and the measured minimum.

## Mission requirements in the editor

**Player feedback** — The checklist was hard to find while working on the ship. Choosing a machine often replaced the objectives with its inspector. The 60-second chart gave little help deciding what to fit.

**Hypothesis** — Keep current values and targets together during refits. The player should be able to spot a remaining shortfall and predict how a move affects qualification without leaving the deck.

**Experiment** — A [persistent row](docs/morrow-mission-preview.png) follows the active mission. Hover for the gap. Preview changes without committing. The ship still needs a dock test for cutouts, sustained thrust and the D02 breach drill. The [mission check](docs/morrow-mission-check.png) compares the prediction with the test. The engineering graphs remain available for diagnosis.

**Observed** — In Mirror freight a fifth full pod brought the payload to 23 t. At the tested position on D05 the ship could arrive ten hours early but lacked 7 t and exceeded the trim limit by 5.29 percentage points. In Closing window the stock drive at full throttle lost thrust during the test. The report identifies the cutout and separates starting thrust from the minimum.

**Keep for playtesting** — Watch whether the player notices both freight shortfalls during placement and can explain why a promising estimate can fail under load. Check whether the denser header makes the instruments hard to read at smaller window sizes.

## Direct routing and editing

**Hypothesis** — A [diagonal route](docs/morrow-diagonal.png) should remove arbitrary jogs and leave a reason to choose where the lines run. Look for cases where a player deliberately keeps a longer shared route to save brackets or avoid a bridge.

**Playable rule** — New connections take clear angles on each deck. Older installations keep square runs. **Shift+D** compares both paths through the same pins. Drag a span perpendicular to itself, snap onto another tray or place bends. Deck changes still need a passage. Delete removes just the chosen line. Enter, Esc or clicking outside the plan saves the change. Right-click discards it. Simply looking at a detour leaves it pending.

**Observed** — On the original fit the drive cable shortened from 9.33 to 8.24 m. Its existing bridge remained. Repeating the comparison across the ship found shorter coolant lines that added bridges. Keep both routing styles for playtesting. A slight angle can escape the parallel clearance rule, so watch for near-parallel runs used to bypass crowding.

## Balance, steering and travel time

**Player observation** — Moving heavy machinery across the ship barely seemed to move the centre of mass. On the 110 t tug a full 5 t freight pod moved 4.98 m to starboard shifts the centre by 22.6 cm. The [Balance preview](docs/morrow-balance.png) shows the movement at a larger scale, the part’s mass share and the steering margin. Keep the equipment masses for this test.

**Hypothesis** — A gyro can cover small imbalances. Larger loads should reward rearranging the ship. Compare how often players move freight, change a gyro setting or install another gyro after seeing the cost.

**Tuning** — Pool gyro power after supply limits and condition. A healthy unit at full setting uses 5 kW even at rest and weighs 3 t. The first unit gives 9 kN·m. Each additional full unit adds half the previous gain, approaching 18 kN·m in total. Two half-powered units give the same authority as one full unit. This is a game balance rule. Automatic power draw in response to steering demand remains an open design choice.

**Dock trials** — Mirror freight with seven full pods, 32.2 t of payload and 50% throttle. The same cargo was aboard for each run.

| Layout | Gyro input | Worst trim loss | Lowest thrust | Projected arrival against 3 weeks |
| --- | --- | --- | --- | --- |
| All pods on D05 | 5 kW | 16.70% | 7.50 kN | 39 hours late |
| Same load plus a second gyro on D03 | 10 kW | 8.35% | 8.25 kN | 21 hours late |
| Original gyro, three pods moved up | 5 kW | 0% | 9.00 kN | 8 hours early |

**Travel** — The minute-scale trips felt short for a major refit. Longer routes keep the required acceleration close to the earlier jobs with deadlines of 10 to 21 days. The [flight graph](docs/morrow-flight.png) plots speed against distance. The dashed curve meets the deadline exactly. Compare it with the current fit or the trial minimum. Hover to read elapsed time and speed on either side of the thrust reversal.

**Keep for playtesting** — The freight test rewards moving payload, but it leaves open whether a second gyro is worth fitting for smaller imbalances. Watch whether players can predict a missed deadline from the graph and distinguish a lack of thrust from excessive trim loss. The flight estimate assumes constant mass and sustained thrust. Endurance, fuel use and breakdowns in flight remain untested.

## Quarter turns on deck

**Hypothesis** — Turning a long machine across a deck can free space beside a bulkhead. The same turn can put its casing across a tray. Watch whether players use the footprint and port locations to predict which lines will need attention.

**Dock check** — On the original fit, turning Chamber 10 clockwise by 90° put the fuel inlet aft and kept it low. The attached runs grew by 5.7 m in total and gained one bridge. A separate line to Pickup 21 needed a detour. Turning back restored the original routes.

**Open question** — A [sideways thruster](docs/morrow-quarter-turn.png) can counter yaw at the cost of power and potential roll. A mission credits only forward thrust. Check whether players find a reason to use side thrust for trim and can tell which way the engine pushes from the plan.

## Diagnosing a cooling circuit

**Reading a pipe** — A player tried to locate a routing error on a clear pipe because the whole line turned red when a manifold lacked its trunk. A dashed teal pipe now traces to the first missing connection, isolation or offline stage. The implicated port gets an amber marker. Keep this distinction for playtesting. Check whether players go to the open port before moving a bend, and whether they can tell an idle loop from a disabled one.

**Player observation** — Clicking a pump showed the heat it carried. That left the player guessing whether the pump or the radiator was too small.

**Hypothesis** — Showing each stage's request beside its effective capacity and the temperature trend at each machine should help players predict which change will improve cooling.

**Dock check** — After allowing for full-width trays, [Pump 09](docs/morrow-cooling-flow.png) received 32.2 kW of requests after 16 seconds at full throttle. It could pass 14.1 kW to Radiator 11, which allocated 14.0 kW. The return paths lost 5.5 kW, leaving 8.5 kW of cooling. Both stages limited flow. At half throttle the drive reached 88.6 °C after 15 minutes.

**Keep for playtesting** — Watch whether players can tell when overhauling a pump alone will help, trace a shared radiator back to the right branch and distinguish a steady hot drive from one heading for a cutout.

## Tray clearance and reuse

**Player observation** — Direct runs made a tangle, and the edge of a tray could overlap equipment even when its centreline was clear.

**Hypothesis** — Showing the width of a tray and offering a route along existing supports should make it worth reserving a corridor between machines. Watch whether players compare support mass, slot use and transmission before accepting a longer run.

**Experiment** — A [one-metre tray](docs/morrow-tray-clearance.png) needs half a metre on either side of its centreline at both heights. A short straight lead joins each socket to the first support. Its length counts toward losses. Old layouts can keep [blocked bends](docs/morrow-tray-blocked.png) for repair. The starter fit moves Pump 09, Manifold 24 and Radiator 11 and gives the main drive a diagonal coolant return.

**Prefer existing trays** — Press **P** to try sharing at the chosen height. Keep the original pins and add editable nodes. The search tries one shared stretch between each pair of anchors. It accepts up to 20% extra length when support mass falls, bridge count stays level or falls, and no line takes on extra congestion. The length limit is a tuning choice. A player can route farther by hand.

| Dock check | Cable or pipe length | Transmission | Support mass change |
| --- | --- | --- | --- |
| [Two thrusters with separate supplies](docs/morrow-reuse.png) shared 24.0 m and used two of five slots | 31.8 → 33.2 m | 86.3% → 85.8% | −180.9 kg |
| [Pickup 21 on D03](docs/morrow-reuse-stock.png) shared 5.8 m and removed a bridge | 28.1 → 28.1 m | 66.1% → 71.8% | −67.6 kg |

**Keep for playtesting** — The two cases give different reasons to share. It remains unclear whether players spot the opportunity before drawing the next line, or how often they keep a slot free for a later coolant pipe.

## Permanent cable trays

**Hypothesis** — Letting players lay steel before connecting equipment may change the order of a refit. Watch whether players plan a common corridor, leave a spare slot for maintenance or reclaim unused sections to improve trim.

**Experiment** — In Trays, press **L** and [lay a section](docs/morrow-lay-tray.png) on the floor or ceiling of the current deck. The ladder pattern marks permanent steel. Each section costs 8 kg/m, reserves clearance, and can hold a hatch open. Crossings at the same height need a bridge even if the trays are empty. Cables and pipes still connect at their own ports. Automatic supports fill any gaps.

**Dock check** — A 25 m section added 199.7 kg before any cable was installed. A [thruster cable](docs/morrow-tray-loaded.png) reused 24 m of it and occupied one of the five slots. Removing the cable left the steel in place. Removing the permanent section first left the cable working on automatic supports. Tracing a section already carrying a cable added no extra mass.

**Keep for playtesting** — The immediate benefit is control over the layout during a refit. Empty supports carry a weight penalty and currently save no installation time or money. Check whether players choose to keep them through a second refit. The automatic suggestion still considers one straight stretch at a time between pinned bends.

### What does laying trays first buy?

**Observation** — On a partly outfitted D03, a field lead reused 4.36 m of permanent tray and needed 2.84 m of automatic supports. Only the permanent sections looked like trays. Trays now draws the automatic sections with dashed rails and reports how much steel is empty.

**Earlier comparison at 8 kg/m for both supports** — With the same permanent trays in place, the direct route required 6.70 m of new supports. Reuse saved 31 kg of additional steel for 0.50 m more cable and about 0.58 kW less field capacity. But 48.29 m of permanent tray was still empty, weighing 386 kg. The two decisions have different payoffs. Reusing steel already installed can make sense even when installing it in advance would have been a poor trade.

### Direct mounts and service trays

**Hypothesis** — Players may use light mounts for a single cable, reserve a tray for a busy corridor and reinforce just the shared stretch when a refit adds a load. Choosing the path during installation should make that decision possible before committing a line.

**Playable rule** — Direct mounts hold two slots at 3 kg/m and disappear with the last line. An open service tray holds five at 8 kg/m and stays until removed. A coolant pipe fills a direct mount. Parallel paths within a metre still share five slots. Apply the worst overload once per stretch. These values are for playtesting.

**Interaction** — Start at either port and [pin nodes on the deck](docs/morrow-lay-nodes.png). Choose floor or ceiling on each deck. Snapping and suggested detours keep the hand-placed nodes. Hover the destination to check the complete run. Select dashed mounts in **Trays** to reinforce just that section. Removing the tray leaves every connected line in place.

**Dock checks** — A [third cable on direct mounts](docs/morrow-upgrade-tray.png) cost all three lines about 13 percentage points of transmission over the shared 14.57 m. [Reinforcing that stretch](docs/morrow-upgrade-done.png) added 72.9 kg and cleared the crowding loss. On the D03 field lead, upgrading only the diagonal approach cost 13.0 kg and left the short direct section at the chamber alone.

**Balance** — Charging all neighbouring services against one pair of clips left the starter ship only 0.78 kW for a 3 kW start. Separating the two-slot mounting limit from shared clearance and fitting permanent trays along the stock ship’s busy runs brought this to 4.05 kW. Existing refits keep their own tray layouts.

**Open question** — Retrofitting has the same final mass as planning ahead. Laying a tray first gives a snap target and reserves space through future refits. Watch whether players use that advantage or wait for a crowding warning every time. Keep the upgrade for playtesting. Revisit installation time and disruption when engineering work has a cost.

**Routing grid** — Try [half-metre steps](docs/morrow-route-grid.png) for placing a second line parallel to the first. **G** cycles through the equipment spacing, half steps and free positioning. **Shift+S** controls rail snapping independently. Watch whether players can run lines past existing supports on the first try. If they keep undoing jumps to a rail, revisit how close the pointer must be for a rail to take priority.

**Terminology** — A service tray is the open ladder carrying separate lines. Reserve *conduit* for a possible enclosed run that trades access for protection. Damage resistance and maintenance effort are still design ideas.

### Component guides

**Hypothesis** — A player who can compare the rating, requested load and available output should be able to predict which part needs work before stopping the core or ordering full thrust.

**Dock check** — Generator 03 met its normal 13.8 kW load at both dial settings. At 100%, [4.05 kW reached the starter](docs/morrow-starter-ready.png) after the essential loads transferred. At 90%, [only 1.78 kW reached it](docs/morrow-starter-short.png). The chamber required 3 kW. The actual starts matched both forecasts.

**Keep for playtesting** — Watch whether players can identify the limiting part and predict which change would restore the margin. In particular, check whether a cold pump’s zero request and its connected heat load are distinguishable, and whether the guide for a shared fitting makes the source of the limit clear.

## Cold starts and backup power

### One generator outlet

**Player feedback** — A dedicated generator outlet made ignition look like a separate service. The pickup also switched loads automatically, hiding a decision that could belong to the engineer.

**Current experiment** — Supply a pickup’s ignition input from the ordinary power network. A two-input panel controls which loads transfer when the reactor stops. The ignition branch can be isolated without affecting those loads. A generator can also supply ignition directly if its only outlet is free. The [panel readout](docs/morrow-panel-ignition.png) predicts a cold start with that chamber offline, including any essential loads that switch sources.

**Dock check** — With the stock wiring, Generator 03 supplied the same normal load at 100% and 90%. The projected 3.18 kW at full output sustained the four-second, 3 kW start. The 1.22 kW at 90% was insufficient. Panel 23 [transferred Pump 09 and the drive](docs/morrow-panel-transfer.png) to generator power while Pump 12 stopped. In a separate test a second generator took over during ignition.

**Playtest question** — Can a player predict which pumps will survive and whether the chamber will restart before stopping it? Keep the ordinary connection for testing. Watch whether players can find the ignition input on a pickup and distinguish its role from the pickup’s output.

### Earlier dedicated starter experiment

**Hypothesis** — A generator earns its space if choosing where to connect it determines which systems survive a reactor trip. Watch whether players test a shutdown, discover a dependency and change their wiring or operating procedure.

**Experiment** — A [starter cable](docs/morrow-cold-start.png) connects one generator to one pickup. A cold chamber needs 2 kW plus control power at a linked pickup for four seconds. The original fit needs 3 kW. With several leads, the chamber uses the one with the most spare power. When the reactor stops, each generator backs up the loads on its own pickup. Pumps, gyros and air take priority over ignition. The drive gets the remainder. A live reactor can run without its starter.

**Observed** — On the original fit at half throttle, stopping the core left Pump 09 fully powered and Pump 12 idle. Thrust fell from 8.9 to 1.5 kN, then to 0.5 kN during ignition. Moving the lead to Pickup 21 kept Pump 12 running instead. That pump cools the generator itself. In a separate rebuild only 1.33 kW reached the starter after priority loads. Isolating the gyro freed enough power to restart.

**Keep for playtesting** — The cable creates a choice between protecting reactor cooling and protecting the generator’s cooling. The power and duration are tuning values. Check whether players can predict the result before a trip and whether they find a reason to move the lead or install a second generator.

The [service filters](docs/morrow-service-shadows.png) now leave other lines visible as shadows. Check whether players can plan around crossings without repeatedly switching to All systems.

**Reading an idle line** — A second clear line looked broken when a chamber was cold. Keep the service colour on dashed idle lines and show the cause at the affected part. A pickup can have a useful burn limit at zero current output. Ignition can also be ready while the chamber has only passive cooling. Watch whether players can distinguish those states and identify when a reroute would help.

## Switching and blending power

**Hypothesis** — Trading one output for a second input gives players a reason to trace the actual sources behind a critical load. Check whether they can predict what will still work after losing the reactor or a generator.

**Experiment** — A [power panel](docs/morrow-two-inputs.png) can reverse one free jack. A preferred input leaves the other on standby. The panel can also regulate two inputs onto its DC bus in ten-point increments. A blend costs 3% in conversion on top of the ordinary 2% panel loss. A dead input transfers the load automatically. A live, saturated input can still leave a shortfall.

**Observed in simulation** — Scrubber 02 kept its 4 kW through shutdown and restart, then returned to the 70/30 target. Two routes can still lead back to the same generator. The panel reports that dependency.

**Keep for playtesting** — Watch for reasons to blend instead of always choosing a preferred feed. The conversion loss and the choice to require manual rebalancing under overload are provisional.

## Fuel use and standby power

**Hypothesis** — If backup power costs more fuel, the player has a reason to move everyday loads onto the reactor while keeping a generator and a working restart plan.

**Experiment** — The yard supplies a common fuel. The core uses 20 g per generated kWh and a generator uses 200 g. Both rates are tuning values. Only actual output draws fuel, including losses and ignition. Keeping a generator ready costs space and mass, with no idle burn. The [Power view](docs/morrow-fuel.png) compares the split of generated power and fuel use. Dock trials measure consumption on a copy. Trip estimates use the flight time at the current thrust, or the lowest tested thrust and mean fuel rate after a trial.

**Earlier two-outlet fit** — At half throttle, Generator 03 supplied about 27% of the power and used 79% of the fuel. For the second fit, move Panel 22’s trunk from Generator 03 to jack C on Panel 23 using the default diagonal route. Leave the starter cable on Pickup 20.

| Layout | Thrust | Fuel per day | Estimated fuel to Kite Yard | Available to restart |
| --- | ---: | ---: | ---: | ---: |
| Original wiring | 8.92 kN | 81.9 kg | 1,051.4 kg | 4.37 kW |
| Generator on standby | 8.91 kN | 24.2 kg | 310.6 kg | 2.61 kW |

Both fits miss the ten-day deadline at this throttle. The [second trial](docs/morrow-fuel-trial.png) saved 40.1 g in a minute despite slightly higher electrical losses. After a shutdown the standby fit fell short of the 3 kW needed for ignition. Reducing Gyro 01 to 90% allowed a restart.

**Keep for playtesting** — Watch whether players check the restart margin after making a more economical design. The meter does not yet constrain dispatch. Fuel tank capacity, carried mass, refuelling and operating costs remain open.

## Liquid hydrogen, balance and reactor controls

**Hypothesis** — If each tank feeds specific machines, the player may move a tank, change its fill or reroute a load after seeing the ship at the end of a burn. An independent generator feed should also give the engineer a reason to keep a reserve even though carrying it costs acceleration.

**Experiment** — The [Fuel layer](docs/morrow-fuel-tanks.png) separates the pink supply hose from the orange metered injector outlet. Each tank has two independent outlets. One long line can limit one consumer without throttling the other. The prototype allows 15% pressure margin before supply pressure limits peak flow. It charges only the mass actually consumed. Several injectors on one chamber divide the burn in proportion to their delivered capacities.

**Why the tank is large** — A liquid hydrogen density of [70.8 kg/m³](https://www.energy.gov/sites/default/files/2022-03/Liquid%20H2%20Workshop-Chart.pdf#page=2) gives about 12.7 m³ for 900 kg. A 2.2 m diameter vessel with a 2 m cylindrical section and two hemispherical ends holds about 13.2 m³. Its 4.2 m overall length fits inside the 4.45 × 2.54 m deck footprint. The 250 kg dry mass is a tuning assumption. Insulation, boil-off, tank pressure management and refrigeration remain open.

**What we burn** — The game treats hydrogen as expendable working mass. The existing 20 g/kWh for the core and 200 g/kWh for the generator make the difference visible over weeks. These are fictional consumption rates. [Deuterium–tritium fusion](https://www.iter.org/fusion-energy/what-fusion) uses specific isotopes and releases a great deal of energy from very little fuel. A [rocket’s thrust also depends on exhaust mass flow and velocity](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/specific-impulse/). A future design could separate the energy source from the material expelled for thrust. [Antimatter storage](https://home.cern/science/physics/antimatter/) would add a containment problem of its own.

**Control power** — Each connected, available module adds a fixed load. The [chamber panel](docs/morrow-control-power.png) shows the totals by stage. Ignition takes 2 kW plus all controls for four seconds through the starter lead. Once running, each chamber supplies its own controls before exporting power. A second pickup increases both useful capacity and control demand. Isolating it saves 150 W. The internal bus stands in for separate control wiring.

| Part | Control load | What it represents |
| --- | ---: | --- |
| Injector | 100 W | Metering valves and servos |
| Field coil | 400 W | Field regulation and protection |
| Pickup | 150 W | Converter controls |
| Chamber | 200 W | Sensors and safety interlocks |

**Observed at half throttle** — On the original fit Generator 03 takes 2.77 kg/h from Tank 27 and Injector 18 takes 0.74 kg/h from Tank 28. At constant demand Tank 27 empties in about 325 h with 660 kg still in Tank 28. The predicted centre of mass moves 9.9 cm forward, 4.0 cm down and 1.5 cm to starboard. Trim loss rises from 0.54% to 1.31%. Feeding both from Tank 28 while leaving Tank 27 full and disconnected shortens the time to the first interruption to about 255 h. Losing a common supply stops both the reactor and its backup.

**What the forecast means** — The yard removes mass at each tank as time runs. Burn preview holds the current forces and rates fixed, then recalculates mass, centre and trim just before the first supply runs out. A fresh solve at the projected halfway fills agreed with the forecast. Events after a supply fails require a new power and thermal solve. The mission comparison is advisory while there is no travel phase.

**Keep for playtesting** — Watch whether the preview changes a placement or a wiring decision. If players always fill every tank and ignore the shift, check how often it crosses the gyro limit before adding more tank types or a price for fuel. Test whether players understand why starting power changes after adding parts and whether they can diagnose a failed restart from the chamber panel.
