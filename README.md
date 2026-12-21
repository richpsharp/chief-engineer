# Chief Engineer

## Morrow · Open Yard

Double-click **derelict.cmd** on Windows or run `scenes/derelict.tscn` with **F6** in Godot 4.6. The game starts fullscreen. Press **F11** in the yard or on the mission board to switch between fullscreen and a window. **F5** still launches the original console.

![The mission board compares a passenger ferry job with Morrow’s current fit](docs/morrow-missions.png)

### Choose a mission

Pick a job and **Take mission** to work on your current refit with time paused. **M** reopens the board. **Esc** returns to the ship without changing jobs. **Free refit** clears the contract. Your equipment, routes and pending conflicts stay in place either way.

| Mission | Minimum load | Route | Challenge |
| --- | --- | --- | --- |
| Shift change | 10 people | 25.4 million km in 2 weeks | Fit enough occupied quarters and supply the scrubbers. |
| Mirror freight | 2 people and 30 t | 57.2 million km in 3 weeks | Keep trim loss at or below 2% with the cargo aboard. |
| Shelter run | 8 people | 19.5 million km in 12 days | Vent D02 aft in a separate drill. Keep all occupied berths pressurized and enough scrubbers powered for everyone. |
| Closing window | 6 people and 18 t | 24.9 million km in 10 days | Sustain enough forward thrust with a full repair crew and their steel. |

The [mission requirements](docs/morrow-mission-fit.png) stay above the deck controls while you select equipment, route lines and change views. Hover over a requirement to see the target and any shortfall. A check means it meets the target, an amber dash marks a shortfall and a hollow circle means the result is pending.

Watch the [placement preview](docs/morrow-mission-preview.png) as you move equipment. It shows the effect on cargo, trim, required thrust and travel time before you commit. If the layout has conflicts, the crew and cargo counts still update. Performance checks wait for clearance.

People include crew. Click **Quarters** or **Freight** on the ship to adjust occupancy or load with **− / +**. Each full pod carries 4.6 t of freight and adds 5 t to gross mass. The board estimates travel time from the current load and throttle.

Hover over the [speed graph](docs/morrow-flight.png) to read elapsed time, speed and distance. The solid line shows the ship. The dashed line gives the speed required at each point to arrive on the deadline. The ship starts at rest, reverses thrust halfway and brakes to a stop. At a fixed load and distance, quadrupling thrust halves travel time.

Choose **Check mission** (**T**) for a [comparison of your estimates and test results](docs/morrow-mission-check.png). The dock tests a copy for 60 seconds at the current throttle. Travel time uses the lowest forward thrust seen in the test. Keep air at 90% or higher, support everyone aboard and avoid new cutouts. **See D02 drill** opens the [evacuation test](docs/morrow-mission-drill.png) in Rooms. **Engineering data** shows the original thrust and temperature graphs.

After a check, the editor shows **Tested** with the measured minimum thrust and peak temperature. **Results** (**T**) reopens the report. Previewing a change temporarily shows estimates. Cancel the preview to restore the result, or commit the change and test again.

The deadline applies to the projected journey. Take as long as you need in the yard. Jobs end when the ship [qualifies at the dock](docs/morrow-qualification.png). Your active mission is saved with the refit. Run a fresh trial after editing, running the ship or reloading.

### Work in two views

![Previewing a fuel line from Injector 18 on D04 to the underside of Chamber 10 on D03](docs/morrow-inlet.png)

- **Ctrl+scroll** over either drawing to move one deck up or down while keeping your zoom and position within the hull. You can also use **Page Up / Page Down**, click **D01–D05**, or click a machine in the upper drawing to open its deck below. Bow is right in both views. Port is at the top of the plan.
- Press **Esc** to return to **All systems** on the same deck at the same zoom. If a tool or dialog is active, **Esc** handles that first. In the line editor it saves the route.
- Drag from stores into either drawing. The elevation sets the deck and fore–aft position. New parts start on the centreline there. The plan lets you position a fitting across the beam and see its footprint. You can drag from one drawing to the other.
- Hover over a part in either drawing and press **E** to copy it, or select it and click **Copy**. With the pointer over empty space, **E** uses the selection. A new unit keeps the orientation, dial and controller settings, with fresh hardware and free ports. **Q** turns the preview. Click to place one or **Shift+click** to keep placing copies. **Esc** cancels the preview. **Ctrl+Z** undoes one placement at a time.
- Press **Shift+S** or click **Grid snap** while placing or moving a single part. Dots mark centres that leave [at least 1 m between casings for trays](docs/morrow-grid.png). In plan, a gold diamond marks the exact mirror of a matching part across the centreline, even if you placed it freehand. Press **Shift+S** again for tight fits or overlapping drafts.
- **Fit transit**, **Cut / patch** and **New hatch** use the same grid switch. Transits snap along the wall. New deck openings snap on both axes in plan and along the centreline in elevation. Dots show alignment, and red previews flag conflicts. Existing hatches stay selectable at their original locations.
- A gold count marks fittings that overlap in profile. Select them individually in plan. Use the elevation to mount equipment on the exterior centreline rails.
- Hover a run to see its installed length. **Along decks** includes bends and diagonals on each deck. **Rises & drops** includes deck crossings and the climb or drop between a port and its tray, even on a single deck. The automatic router compares detours around equipment through clear openings and the lift. Machinery blocks both tray heights. Covering a fixed bend or crossing marks a conflict. **Cut / patch** in plan places an opening to the next deck down, or up from D05. An elevation cut starts on the centreline.
- **Balance** (**4**) shows pitch, yaw, roll, side thrust and remaining gyro authority. Drag a machine in plan to see its share of the ship’s mass and the [shift in the centre of mass](docs/morrow-balance.png). The green tick marks the previous position. Gold marks the preview.
- Hold **WASD** to move around the deck, or hold **Ctrl** and drag with the left button to pull the plan under the pointer. Starting from both views opens the larger plan. Dragging from the small plan also zooms in on the point you grabbed. You can pan between clicks while placing parts or routing a line.
- **F** focuses the plan. Use the wheel or pinch to zoom. You can also pan with a middle drag, a two-finger pan gesture where supported, or the **Pan** button and a left drag. Click **Pan** again to edit. **Fit deck** shows the whole floor. **Both views** restores the linked drawings.

### Inspect demand and capacity

In **All systems** (**1**), click the body of a part. Its guide compares the rating, the load requested at current settings and the capacity available in this installation. Red marks unmet demand. The figure at the top shows current output. Clear the selection to return to the ship totals.

Read **IN**, **OUT** and **DEMAND** along the bottom. For example, [Injector 18](docs/morrow-injector-flow.png) shows its actual hydrogen intake and control power, how much burn it supplies, and the hydrogen the requested burn would need. This separates an idle machine from one that can’t keep up.

- A [drive at full throttle](docs/morrow-component-guide.png) can ask for more power than its source can supply. **Full drive** estimates thrust with all engines commanded to full, keeping the local settings, essential loads, cable losses and exhaust paths. The ship also loses forward thrust to trim.
- Chamber demand includes controls and connected loads. Parallel modules divide the requested burn in proportion to their delivered ratings unless a controller assigns priorities or shares. A pickup’s burn share and the electrical load on its outlet can differ.
- Pumps and radiators show the current cooling request and the heat their loads generate. A cold circuit can have a zero request. Click **Cooling** for the full flow breakdown.
- A fitting shares the capacity of its source or sink. **This path** counts just its branches. **All demand** includes other equipment sharing that capacity. Passive fittings show design estimates and have no live meters.
- **Needed here** on scrubbers and gyros is what remains after the other units contribute. Freight and quarters show the mission load left after counting the other pods or berths. A tank compares usable hydrogen with 24 hours of requested load. Its time to empty uses actual consumption.

### Balance a load

Pitch, yaw and roll share one steering budget. Trim loss starts when their combined demand exceeds gyro authority. A [sideways engine](docs/morrow-quarter-turn.png) still draws power and can change yaw and roll. Only thrust along the ship’s length counts toward travel time. A full gyro weighs 3 t and draws 5 kW even at rest, plus losses in its supply line. Its dial trades power for steering. The first fully powered gyro provides 9 kN·m, the second adds 4.5 and the third adds 2.25. Equipment shows the gain from adding another gyro with 5 kW available. The connection preview shows what the bus can actually deliver.

Try **Mirror freight** with seven full pods. Compare moving a pod to the opposite side with moving it up a deck. Watch pitch, yaw, trim loss and the estimated arrival time.

### Move or turn an assembly

![Drawing a box around four pieces of the reactor on D03](docs/morrow-box.png)

1. Drag from empty space, or press **G** for **Box select** to start over a line or machine. Catch the centres of parts in the plan for one deck or the elevation for several. **Shift-drag** adds another box. **Shift-click** toggles one part, even on another deck.
2. To move a reactor, start with its chamber and choose [**Include reactor**](docs/morrow-selection.png). This follows fuel, field and plasma lines through fittings across decks. Power and cooling stay connected. Add pumps separately if you want them to move too. Click a row in the parts list to leave it behind.
3. Hover **Up one deck** or **Down one deck** to [preview the move](docs/morrow-group-preview.png). Click to commit. On a narrower deck the group may shift sideways or along the ship to fit. For precise placement drag a selected part, or click **Move group**, change decks with **Page Up / Page Down** and click to place. **Esc** cancels. **Ctrl+Z** undoes the whole move.
4. Hover **Turn 90°** to [preview a group turn](docs/morrow-group-turn.png). The gold pivot in plan marks the centre of the selected footprints across all decks. Click or press **Q** for clockwise and **Shift+Q** for counterclockwise. You can also turn during a drag or **Move group**. One undo reverses the combined move and turn.

If a centre or pinned bend would leave the hull, the ship stays unchanged. Press the same shortcut again to try a half turn, or reposition the group. Hull clamps must stay on their rails.

Spacing and port assignments stay intact. Internal lines carry their hand-placed bends and tray heights with the parts. **Keep bends** starts on and pins usable automatic bends if the router would redraw them. Switch it off to let automatic lines find fresh paths. Openings stay with the ship. A line leaving the selection keeps its outside endpoint and the pins on decks it still crosses. Check the preview for changed paths, total length and conflicts. You can leave a move as a draft and clear conflicts later.

Press **Delete** or click **Delete group** to remove the highlighted parts and their attached lines. Unselected equipment stays in place. **Ctrl+Z** restores the parts and connections in one step.

### Lay out a refit before clearing space

![A pump placed across a bulkhead and existing services on D03](docs/morrow-conflicts.png)

- Drop equipment where you want it on a deck or exterior rail. Try placing a freight pod directly on top of the chamber. The yard pauses and stripes conflicting items in both views. Continue editing, including on other decks. **Hide** closes the list while you work.
- **Review conflicts** reopens the list. Select a row to find the problem. For two stacked parts, the two **Move** buttons let you choose either one. Click its new position in the drawing. **Ctrl+Z** and **Ctrl+Shift+Z** work throughout the refit.
- If a machine or partition covers a cable or pipe, [compare the proposed detour](docs/morrow-detour.png) in teal with the original span in dashed red. **Accept detour** approves the new path for that line, **Edit route** lets you choose it yourself, and moving the obstacle away frees the original path.
- A [blocked manual bend](docs/morrow-draft-route.png) stays in place. **Enter** or **Esc** saves an unfinished route. Move the obstruction, drag the bend clear, or use **Reset route** to release the pins.
- The yard autosaves unfinished layouts. Clear all conflicts before resuming, checking a mission or running a dock or isolation test. Time stays paused after the last fix. Press **Space** when ready.

### Connect fixed ports

![Chamber 10 in All systems with its fuel inlet highlighted. Arrows point in at the fuel and field inputs and out at the plasma and hot coolant outlets.](docs/morrow-ports.png)

- Open **All systems** (**1**) to see every port. In **Power** (**2**), **Cooling** (**3**), **Reactor** (**5**) and **Fuel** (**8**), other services remain visible as [faint lines](docs/morrow-service-shadows.png) in both views. You can click through them to work on the selected service.
- **Reactor** groups the injector, field coil and plasma lines. On the original D03, hover over **Plasma divider 26** to [highlight the light blue circuit](docs/morrow-plasma-route.png) from Chamber 10 to Pickups 20 and 21. The view shows every port on reactor components and the generator’s power outlet. Drag from the [chamber’s coolant outlet](docs/morrow-cooling-port.png) to switch directly to Cooling.
- Click a machine body and press **F** to see its ports up close. Hover a port to identify its line or see which fitting it needs. Arrows show flow.
- Drag between matching ports for a quick connection. For a [hand-routed line](docs/morrow-lay-nodes.png), click a free port at either end, click the deck plan to pin numbered nodes, then click the other port. Hover the destination to check the complete route and its peak slot use. On a fitting with several free jacks, pick the exact one.
- While laying trays, connecting ports or editing a line, press **G** or click **Grid** to cycle **Coarse → Fine → Off**. Coarse uses the equipment grid (about 1 m). [Fine adds half steps](docs/morrow-route-grid.png) with brighter dots at the coarse positions. The grid starts off and remembers your choice across routing tools for the session. Switching grids leaves existing nodes in place. In selection mode, **G** still starts box selection.
- **Shift+S** toggles snapping to existing mounts and trays. Nearby rails take priority over the grid. Turn both off for free placement.
- The deck and height button switches between floor and ceiling for this deck. Switch decks to add nodes along the way. The router crosses each deck boundary once. **P** can add bends between your nodes to reuse supports.
- **Right-click**, **Backspace** or **Ctrl+Z** removes the last node. **Esc** cancels the unfinished line. After connection, **Ctrl+Z** undoes the entire run.
- Press **Q** or click **Turn 90°** to turn a selected part clockwise in the deck plan. **Shift+Q** turns it counterclockwise. Two turns reverse it. You can also turn a part while placing or dragging it in either view. The casing and its ports turn together. Low connections stay low. Check for blocked runs after a turn. **Esc** cancels a preview. **Ctrl+Z** undoes a move and turn together.
- A red × marks a port blocked by the hull. Turn or move the machine to clear it. New equipment starts disconnected. The ship finds a path between your ports and nodes. Use **Edit route** to move a bend or choose a shaft or hatch.

### Split a line

![Three loads on a power panel with a 75% limit on the thruster](docs/morrow-distribution.png)

Each port takes one line. **Filled** ports are occupied. **Hollow** ports are free.

1. Click either filled port on a line. Under **Split line**, choose a passive fitting or a controller. You can switch between them during placement. Press **B** for loose hardware of either type.
2. Move the fitting around either drawing. **Q** turns it. The [split preview](docs/morrow-fitting-choice.png) compares both new legs with the original run, including bridges, tray congestion, mass and transfer. Click to install, **Esc** to cancel, or **Ctrl+Z** to undo.
3. New controllers carry the original line through **B** and **D**. Passive fittings have a square port opposite **B**. **A** and **C** are free for new branches. Hover over a port to see its direction and loss. Drag to connect it to a machine or another fitting.
4. Click the fitting's centre to manage each port by name. **Disconnect** removes one line. **Swap** replaces the fitting in place if everything still fits. Wiring and manual waypoints stay attached. All replacement branches start open at full capacity with protection off.

| Hardware | Deck footprint | Mass | Loss at the fitting |
| --- | --- | --- | --- |
| Power and field splices | 0.85 × 0.85 m | 18 kg | None |
| [Coolant, fuel and plasma crosses](docs/morrow-passive.png) | 0.85 × 0.85 m | 18 kg | 3% straight through B, 10% turning through A or C |
| Active controllers | 1.70 × 1.59 m | 180 kg | 2% on each path |

Both pipe and cable runs still pay for distance, crowded trays and bridges. A shared trunk takes tray slots once. A T in a tray still shows independent lines sharing supports. Only an installed fitting connects the branches.

### Operate a controller

Select a **Power panel**, **Manifold**, **Fuel manifold**, **Field panel** or **Plasma divider**. The meters show the connected loads’ power draw, heat removed or share of the reactor burn. The buttons below the controller name set how the lettered branches share capacity.

- **Limits** keeps the normal supply order. Click a limit to cycle through **100%, 75%, 50% and 25%** of the requested service. These caps stay in effect in all three modes.
- **[Priority](docs/morrow-branch-priority.png)** serves #1 first, then #2 and #3 up to each branch’s request. Click a rank to put it first. Click #1 to move it last.
- **[Shares](docs/morrow-branch-shares.png)** divides available capacity by weight. Click a fraction to cycle its weight from 1 to 9. For a 50/25/25 split, give A two shares and B and C one each. Unused capacity goes to branches that still need it. Different cable and pipe losses can change the ratio delivered at the far end.
- Only branches on the same path compete. Closing a branch takes it out of the split. **Isolate** closes one branch. **Cut all** disables the whole unit. Ignition and reactor controls have their own reservations.
- **Make input** and **Make output** work on all four ports, **A** through **D**. Disconnect only the port you want to reverse. The other lines keep their routes. All four ports can face the same way during a refit. Flow needs at least one inlet and one outlet. To swap to a passive fitting, restore the original port directions.
- On manifolds and field panels, click **Via** to choose one outlet for an incoming branch. A hot coolant return can also **Split** across several pumps. **Priority** and **Shares** divide capacity between inputs using the same outlet. On the radiator side, **Via** lets one pump switch between radiators.
- On a plasma divider, use **Manual paths** to choose one chamber per outlet or **Input priority** to use the first running chamber for all outlets. If all are cold, the first connected, open input is selected for ignition.
- Power panels also have an optional **90 °C guard**. The closest armed panel [cuts the branch](docs/morrow-guard.png) supplying the hot load. All loads on a splice behind that branch lose power together. Check the cooling and click **Reset** on the panel to restore the previous limit. A machine's own 100 °C cutout still requires cooling below 58 °C.
- On the original Morrow, pause, set **Full** throttle and select **Power panel 23** on **D03**. Choose **Priority**, then click B’s rank. Compare the drive and Pump 09 before and after the switch. Try a **60s trial** to see how the temperatures respond. Trials use a copy.

### Give life support two power sources

![Panel 30 supplies Scrubber 02 with 70% requested from the reactor](docs/morrow-scrubber-transfer.png)

1. Open **Power** on D03 of the original Morrow. Select Panel 23, click its **C** input and disconnect the cable. Click **Make output** on C. The drive and Pump 09 now depend entirely on the reactor.
2. Switch to D02. Click Panel 22’s filled **B** port for Scrubber 02. Choose **Power panel** to split the line. Press **Q** twice and place the panel below Quarters 05, to the left of the shaft.
3. On the new panel, click **Make input** on C. Wire it to Panel 23’s newly free C output on D03. Port D still leads to the generator through Panels 22 and 29.
4. Choose **Target mix** and **100% on C** to run the scrubber on reactor power. Stop Chamber 10 and compare the scrubber and drive, then restart the chamber.
5. To blend the two sources, choose **50 / 50** and click **+** beside C twice. The target is now 70% from C and 30% from D. The meters show actual kW after the incoming cables’ losses.

### Combine three power sources

Keep B as an outlet and click **Make input** on A and C. Connect three sources to A, C and D. Choose how the panel draws power.

- **[Input priority](docs/morrow-input-priority.png)** draws from #1 first. If it runs short, the next available source supplies the difference. Click a rank to move it to #1. Click #1 to send it to the end of the list. A restored source resumes its place automatically.
- **[Target mix](docs/morrow-port-mix.png)** sets fixed percentages. Choose **100% on D**, then click **+** beside A three times and C twice to request 50% from D, 30% from A and 20% from C. Each **+** or **−** trades ten percentage points with the largest other share.

**Live inputs** shows what arrives. Both modes keep their settings through a failure. If D goes offline in the example mix, A and C take 60% and 40% of the request. If all preferred inputs go offline, the first live standby takes over. An overloaded source can still fall short of a fixed share. Switch to **Input priority** to use the spare capacity of other feeds.

The panel regulates its inputs onto a common DC bus. Blending passes 97% through the converters before the usual 98% panel transfer. Using a single input skips the conversion loss. **Priority** and **Shares** set how the outlets divide what arrives. Passive fittings have fixed port directions.

### Compartments and isolation

![A power cable prevents the D03 hatch from closing. Both compartments vent during the isolation test.](docs/morrow-breach.png)

1. Open **Rooms** (**7**) on **D03**. Select **Isolation test** and click the main drive at the stern, on the left. Red compartments vent. Teal compartments hold air. Hover over a machine to see whether it shut down, lost power or lost its access route from the lift.
2. Click the striped bulkhead. Select **Main drive 08 · Power** in the crossing list. **Hatch** takes the cable through the crew opening. Even a dead cable holds it open. Click **1** to route through a sealed transit and [compare the same breach](docs/morrow-isolated.png). The report updates immediately. Check the change in length and transfer at the foot of the screen.
3. **Add partition** previews a wall across one deck. Click in the plan where you want the hatch. Machinery, the lift, deck openings and fixed bends need clearance. Select one of your partitions and choose **Move wall** or **Remove**. Moving a partition carries its transits and attached pins. Original bulkheads stay in place.
4. **Fit transit** adds a [numbered, sealed opening](docs/morrow-partition.png) where you click on a wall. Select a crossing line and click its destination number. On a hatch cut between decks, the same tool fits or removes a pressure collar. The lift and original deck passages are sealed.

Time stops in Rooms. **End test** clears the simulated breach. Route and wall edits are saved and **Ctrl+Z** undoes them. A partition adds 150 kg and each transit or collar adds 20 kg.

### Find crowded trays and shafts

![The same branch on D03 with shared spans counted on the left and separate strokes on the right](docs/morrow-tray-views.png)

Click **Inspect crowded lines** or open **Trays** (**6**). Switch between **Floor** and **Ceiling** to inspect one height at a time. Pick a tray in plan or a crossing in either drawing. At the lift, the upper number goes to the deck above and the lower number goes to the deck below. Clicking overlapping lines in a system's deck plan also opens the list.

The colors identify the service. Gold carries power, mint carries coolant, violet marks reactor leads and pink carries hydrogen. In **Counts**, a badge such as **×3** means three independent lines share the same supports. **3/5** means three slots are occupied within the clearance area. The deck plan and the default **Strands** view draw [shared lines side by side](docs/morrow-shared-pipes.png). Each offset line can be picked individually. The offsets leave the physical route and its length unchanged.

Hover a T to see the endpoints and turns. Click it to list every line there, or pick one arm to see just that stretch. Lines share supports and compete for space. Fluids and power only transfer through connected equipment.

Hover over a row on the right to trace that connection in both views. Scroll over the list for more lines. Click a row to isolate the line in an enlarged plan. **Other lines** brings the surrounding services back into view. After you install or cancel, the game returns to the previous deck and zoom.

- Each coolant pipe needs **2 slots**. Each cable, reactor lead or H₂ hose needs **1**. Direct mounts hold **2 slots**, permanent trays hold **5**, the lift shaft has **6 per deck crossing**, and an opening or new hatch has **3**.
- Parallel runs less than a metre apart on the same deck and height share a **5-slot clearance limit** over their overlap. Each direct mount also has its own two-slot limit. The larger overload applies once. Amber means full. Red means the extra lines reduce transmission for everyone sharing that section. A packed route can still beat a long detour.
- **Peak slots** shows the highest fraction of slots occupied along the route. **Original support** shows the load left at the midpoint of the stretch you picked. A pipe can have a clear route while its neighbours are still crowded. The percentage across the top includes the effects of length, bridge fittings and crowding.

### Upgrade a section or lay permanent trays

In **Trays** (**6**), choose **Floor** or **Ceiling**. Dashed rails show direct mounts. [Select a dashed stretch](docs/morrow-upgrade-tray.png) to see how much mass an upgrade would add. **Upgrade to tray** replaces the mounts up to the next turn, branch or change of support. The [same three cables](docs/morrow-upgrade-done.png) now use three of five slots. Each branch keeps its previous supports. A separate tray needs at least 0.1 m of run.

| Support | Slots | Mass | After removing the last line |
| --- | ---: | ---: | --- |
| Direct mounts | 2 | 3 kg/m | Removed automatically |
| Permanent tray | 5 | 8 kg/m | Stays in place |

To reverse an upgrade, select the solid ladder and press **Delete**. The lines stay connected on direct mounts. **Ctrl+Z** undoes either operation. Existing saves keep the supports you explicitly installed. Check **Trays** for crowded runs after the change in direct mount capacity.

To prepare a route in advance, choose **Lay tray** (**L**). Pick **Floor** or **Ceiling**. [Drag out the first section](docs/morrow-lay-tray.png) or click its two ends in the deck plan. Click each subsequent bend to install another straight section. **G** cycles the routing grid. **Shift+S** toggles snapping to existing supports. With the grid off, it also helps align to the centreline and 45° angles.

**Right-click** starts a separate run. **Esc** or **Enter** finishes. Changing deck or height releases the starting point. Each section is a separate **Ctrl+Z** step. A red section can stay as a draft until you resolve the conflict.

Hover a line in the list to see how much of each support type it uses on this deck and level. Empty tray sections take up no slots. A tray through a crew hatch holds it open even when empty.

### Route a pipe or cable

![Previewing a diagonal power line from Panel 23 to Main drive 08](docs/morrow-diagonal.png)

New cables and pipes start with the shortest clear angles between their ports and bends. Existing routes keep their style. Press **Shift+D** while editing to compare diagonals with square turns. The preview measures the actual run including vertical sections and short leads from the sockets.

The [outlined band](docs/morrow-tray-clearance.png) shows the full **1 m tray**. Its centre must stay at least **0.5 m** from equipment on both the floor and the ceiling. Leave a metre between machines for a straight run. A fixed bend too close to a casing stays editable as a conflict.

**Prefer existing trays** (**P**) looks for spare slots at the chosen height. While connecting ports, it toggles a preference for this and subsequent connections in the session. It starts off. While editing an installed line, it offers a change to that line alone. Press **P** again before moving a node to compare with your previous path. The suggested nodes are ordinary bends you can move or remove.

Teal marks [shared brackets](docs/morrow-reuse.png). The editor keeps your pinned bends and crossings. It allows up to 20% extra length if the ship needs less support hardware, with no extra bridges or worse crowding. If it finds no suitable route, the line stays put. For an example on the original fit, try **P** on [Pickup 21’s plasma line on D03](docs/morrow-reuse-stock.png).

1. Click a visible line in either drawing, or choose **Edit route** in the inspector. For a power cable or coolant pipe, select the machine that uses it and open **Power** or **Cooling**. Time stops while you edit.
2. Drag a section sideways using the line or its double arrow. The elbows follow and any deck crossings at its ends stay fixed. To move a single point instead, choose [**Add node**](docs/morrow-add-node.png) or press **N**. Click the line in the deck plan where the **+** appears, or drag from there in one motion. The editor inserts one numbered bend between its neighbours and returns to **Move line**. Drag a number to move it or click it to remove it. Clicking empty deck space still appends a bend.
3. **Rails** (**Shift+S**) starts on. Bring a bend near a dashed tray, or slide a straight section close to a parallel run. The matching rail lights up and the footer names the line. Press **G** for grid alignment while dragging. Inserting a node keeps it on the chosen section. Sliding a diagonal keeps its angle.
4. Pick **Floor** or **Ceiling** for this line on the displayed deck. Each has independent supports and clearance. Changing height changes the vertical length. A shaft or hatch still has to carry lines from both heights.
5. Choose a deck pair for each crossing you want to control. **Use shaft** sends this line through the lift. Click an existing opening in either view to reuse it. **New hatch** lets you try a fresh cut. Press **Shift+S** to toggle the grid independently of snapping bends to trays. Hover in plan to compare length, efficiency and ship performance. Click to keep the proposed location.
6. Each new hatch needs a clear **2 × 2 m square on both decks**. The plan shows obstructions on the adjoining deck. The slot counts include lines with unfixed crossings that would also take the shortcut. There is no charge for materials or simulated damage from a cut in this experiment.
7. **Undo step** or **Ctrl+Z** backs up one change while editing. **Enter**, **Esc**, **Done** or clicking outside the deck outline saves the line and confirmed hatches in one undo step. Right-click or **Discard** abandons the preview. After saving, **Ctrl+Z** restores the previous route.

[**Replace one section.**](docs/morrow-replace-section.png) Open the line, then click a straight stretch in the plan. Two rings mark its ends. Press **Delete** or click **Delete section** to lift it. Click to place new bends from **A** and click **B** or press **Enter** to rejoin. To take out a detour, choose **Straighten** before placing bends. It releases the adjacent corners and keeps ports and deck crossings fixed. While the gap is open, **Backspace** steps back and **Esc** restores just that section. Check the result, then **Enter** saves the route. Use **N** first to set precise cut points on a long straight run.

**Disconnect the whole run.** Press **Delete** on a selected line with no section marked, or on a filled port. Clicking a marked stretch again clears the section selection. Both machines and installed hatches stay in place. On a shared tray, choose the line in the list first.

**Reset route** returns to the floor and clears chosen bends and crossings while keeping the same endpoints. Click a filled port and choose **Disconnect** to free both ends. Use **Cut / patch** to reclaim the space from an installed hatch. Reroute any lines fixed to it first. Lines with unfixed crossings will find another way through.

### Compare the weight of two layouts

Lines on the exact same span share one set of supports. Upgrading adds **5 kg/m** once, regardless of the number of lines. Two trays passing through each other at the same height need one [**25 kg bridge**](docs/morrow-lay-bridge.png), marked by a gold arch. Tees, elbows and crossings at different heights need none. These are prototype tuning values.

Hover a [gold arch](docs/morrow-bridge.png) to identify the services passing over and under. Click the arch to see how many percentage points each line loses at that fitting. At a crossing, the run more closely aligned with the bow and stern goes over. Each line crossing on top incurs a loss equivalent to the floor-to-ceiling round trip on this deck plus 0.5 m. The line underneath and any turning leads incur no bridge loss. The measured length still describes the actual path. The route editor shows total bridge and crowding losses separately.

The preview gives the net change across the whole ship, including any other lines using a new shortcut. The weight changes the ship's centre of mass and acceleration. **Acceleration at equal thrust** isolates the effect of the new mass. The thrust reading below it includes any changes from power delivery and trim.

On the original layout, open **Reactor** and edit the line from Injector 18 to Chamber 10. Compare Floor with Ceiling on D03. Check the number of bridges, the line's transmission and the extra hardware. The example below uses a refit with three coolant pipes sharing supports.

![Earlier example of moving a chamber pipe to the ceiling to relieve the floor tray](docs/morrow-tray-height.png)

### Build a reactor on the decks

The yard opens with a working example. **Log → Remove reactor** pauses the ship and removes just the reactor parts. The auxiliary generator, drive, pumps and other equipment stay aboard. **Ctrl+Z** restores the last layout.

1. Drag a **Chamber**, **Injector**, **Field coil** and **Pickup** from stores to any clear spans. Press **R** for stores after inspecting a machine. Parts can be on different decks.
2. In **Fuel** (**8**), connect an H₂ tank to the pink inlet of each injector and generator. In **Reactor** (**5**), connect the orange injector outlet to **Fuel In** under the chamber and the coil to **Field In**. Link **Plasma Out** to the pickup. Hover before releasing to preview the run and output. The **Link** button also works. Drag the machine body to move it with its lines attached.
3. The injector meters fuel, the field coil confines plasma and the pickup converts it to electricity. The shortest bar shows the limit on the burn. To add capacity at an occupied port, split its line first. A long run reduces what reaches the chamber. Use **Cut / patch** to change the available paths.
4. Pickups on one chamber share a power supply. Under **Power**, connect the pickup to the drive, a power splice or a power panel. Under **Cooling**, connect hot outlets to a pump and pump outlets to a radiator. A **Manifold** can join lines on either side of the pump. Select a part to change its setting, isolate it or disconnect it.
5. A new chamber starts cold. Under **Power**, connect a generator’s **Power out** to the pickup’s **Ignition in**. If the generator already serves a load, click its outlet to split the cable with a power panel or splice. Connect a free output to the pickup. In **Reactor**, select the chamber and click **Start core**. Press **Space** if paused.

### Read an idle line

Hover a **dashed line** to see why it’s idle. A clear plasma route stays blue when its chamber is cold. **Ignition ready** means the pickup has enough power to light the core. Check the separate cooling readout before applying a sustained load. The pickup’s potential includes the effect of its path to the chamber. Its current share rises with the burn.

Click a line and use **Done + locate** to finish the edit and select the part that needs attention. An amber **!** marks a port to check. A red run has a routing conflict. Open **Review conflicts** to locate the obstruction.

### Test a blackout

In **Power** (**2**), select **Panel 29** on D02 of the original Morrow. Generator 03 has a single 24 kW outlet. Panel 29 splits it three ways.

| Output | Destination | Purpose |
| --- | --- | --- |
| A | Pickup 20 | Ignition power for Chamber 10 |
| B | Panel 22 | Scrubbers and gyro |
| C | Panel 23, second input | Standby power for Pump 09 and the drive |

**Cold start** predicts the power that would reach the pickup after the core stops and essential loads transfer. Compare 3.18 kW available at full generator output with 1.22 kW at a 90% dial setting. Both settings cover normal demand. [Limiting A to 75%](docs/morrow-panel-ignition.png) also prevents a restart.

At full generator output and with A at 100%, click **Stop core**. Inspect [Panel 23 on D03](docs/morrow-panel-transfer.png). C takes over from D. Pump 09 stays powered. Pump 12, connected directly to Pickup 21, stops. Isolate A on Panel 29 and check which loads survive. Reopen A to start the core.

A cold startThe [cold start](docs/morrow-cold-start.png) needs **2 kW plus control power for four seconds** at a pickup after cable losses. The [chamber panel](docs/morrow-control-power.png) adds up 200 W for the chamber, 100 W per injector, 400 W per field coil and 150 W per pickup. The original fit needs **3 kW** to start. The running core reserves **1 kW** for its own controls, even at idle. Scrubbers, gyros and pumps get power first, then ignition, then engines. If there is too little to start, reduce a load on that generator or try a shorter route. Losing starting power interrupts ignition. Once the core is running it can sustain itself. After a thermal trip, let the chamber cool, reset it and start it again.

Ignition draws power only during the start. Each chamber uses its strongest connected pickup input. A two-input panel can blend sources or transfer loads, including ignition. You can wire a pickup’s input and output to the same panel if an independent source can start it. A pickup never passes incoming power through to its loads.

### Place tanks and inspect a burn

![Morrow’s hydrogen supply lines and predicted change in trim](docs/morrow-fuel-tanks.png)

1. Open **Fuel** (**8**). Place an **H₂ tank** in either view. It weighs 250 kg empty and carries 900 kg at full fill. Select the tank to fill, drain, isolate or change the load in 90 kg steps. Yard refuelling is free.
2. Drag a pink outlet to the pink inlet on a generator or injector. Each outlet accepts one hose. Both outlets share the same contents. A hose uses one tray slot. A long or congested route costs pressure. The feed pump has a 15% margin before peak flow falls.
3. On Morrow, inspect Tank 27 on D02 and Tank 28 on D04. **Now** through **Dry** preview the balance at the current rates up to the first empty tank. The forecast leaves the ship untouched. Try moving a tank across the centreline or using one tank for both feeds.
4. Let time run to consume fuel. An empty or isolated tank stops supplying both outlets. If the core loses its last working injector, a separately fuelled generator can keep loads on a transfer panel running. Restoring fuel after a shutdown still requires a restart.

### Compare fuel use

Clear the selection in **Power** (**2**) or **All systems** (**1**). The [two bars](docs/morrow-fuel.png) compare each source’s share of the power generated with its share of fuel burned. The reactor uses 20 g per kWh and a generator uses 200 g. Both pay for cable losses. A generator in unloaded standby uses no fuel.

The dock meter records consumption while time runs. **T** measures a minute on a copy. Run it again after a wiring change to [compare the two burns](docs/morrow-fuel-trial.png). With a mission selected, **Power** estimates total trip consumption from current output or the last trial. **Fuel** compares the trip time at current thrust with the first tank to run dry. This forecast is advisory. The mission check still tests the dock trial and its existing targets.

### Find a cooling bottleneck

A **dashed teal pipe** has a clear route through an incomplete or offline circuit. Hover the pipe to see which port needs attention. An amber **!** marks that port when it’s in view. A blocked run stays red. **Review conflicts** locates the obstruction.

Click the pipe to inspect its route. **Done + locate** finishes the edit and jumps to the part, even on another deck. The first machine connected to a **Manifold** or **Coolant cross** determines its role. Connect an outlet to a pump to gather hot returns, or to a radiator to gather pump outlets. Disconnect the machinery to change roles. The circuit still needs a powered pump. A complete circuit can sit idle at 0 kW until something heats up.

Open [**Heat**](docs/morrow-heat-map.png) with **H** or **9**. The hottest machines appear first, with a temperature and rate of change in °C/s. Amber starts at 75 °C. An enabled guard can cut power at 90 °C. Thermal trips occur at 100 °C. Dimmed parts have no simulated temperature. Select a row to find a machine across decks and choose **Inspect cooling** to follow its circuit.

Open **Cooling** (**3**) and click a pump, radiator or machine that produces heat. Follow the rows to inspect attached equipment across decks. Press **Space** to hold the readings.

**Connected · Standby** means a powered pump has a return pipe and a manifold sends the loads to another pump. The **Return path** card shows the selected outlet, the standby outlet and how many machines share that return. **No cooling requested** means the pump has loads but they are cool enough for now.

To run two pumps from one return, click **Inspect Manifold** and then **Split** beside the connected input. The request starts evenly divided across open pump outlets. Click an outlet fraction to cycle its weight from 1 to 9. A weight of 2 on A and 1 on D gives A two thirds of the request. All split inputs on that manifold use the same proportions. **Via** returns that input to its previous single outlet.

The percentages apply to the request. The kW readings show heat actually removed after limits and losses. Select a machine under **Cooling** to compare each pump’s contribution. An undersized or stalled pump keeps its assignment. **Isolate** the outlet on the manifold to redirect that share to the remaining open outlets. Reopen it to restore the split.

![Pump 09 and Radiator 11 under full throttle, with the three machines they cool](docs/morrow-cooling-flow.png)

Read **request / capacity** in kW. The white tick is the current limit. Red shows excess demand. Requests rise as the machines warm up. The pump's capacity depends on power, wear, the outlet path and any valve limits. The radiator sees only what the pumps can pass. By default a shared radiator divides capacity in proportion to those requests. A manifold can change the order or the shares.

**Allocated** is this pump's share. The return pipes and fittings lose some of it before it can remove heat. Check the **°C/s** column to see which machines are still warming. The temperature trend also includes passive heat loss. A circuit can run at capacity and hold a steady temperature.

### Try a refit

1. Hover over machinery to trace its actual connections. Click it to tune, isolate, rewire, overhaul or unbolt it. Select **Power** or **Cooling** on the machine to manage its connection. A cable stays on its chosen port through an outage.
2. Drag equipment to another deck or clamp it to the upper or lower hull. The preview shows the effect before you drop it. For a new unit, drag from the stores strip, or click empty deck space and choose a part. **R** returns to the equipment list.
3. **Balance** shows the centre of mass and the cost of steering. **Cut / patch** opens or seals a cable and pipe passage in a highlighted plate. The lift also carries lines. Extra length costs efficiency. A longer run that avoids a bridge or crowding can still deliver more.
4. In **Free refit**, **Run 60s trial** uses a copy of the ship at its current throttle, including residual heat and repairs in progress. Compare two runs. **Space** pauses the live simulation, so you can test changes from the same starting temperature. **Tab** labels parts. **Esc** cancels placement and finishes a route edit. **Ctrl+Z** and **Ctrl+Shift+Z** restore snapshots around an edit.
5. Open **Log** with **J** to strip Morrow to her hull or restore the original fit. Both operations support undo. The yard autosaves to `user://morrow_yard_v17.sav`. On first launch, the yard imports v2–v16 refits into a separate, paused layout and preserves the old file. The former fixed socket is now D. Existing controller directions, input splits and selected paths carry over. Older generator ignition cables move to the main outlet. If that outlet is occupied, the yard fits a power splice where space allows. Check for loose cables and add two-input panels for any loads that need backup. Pre-v14 refits need tanks and hydrogen lines before they can supply power. It carries over equipment orientations and unfinished drafts from v10 onward. Check for blocked ports or bends where the wider trays need more room. It retains existing walls from v9 onward and fits bulkheads in clear spaces on earlier versions. Check the crossings in **Rooms**. Existing v7 fittings become compact controllers with the same jack assignments. For older refits the yard locks in the previous automatic connections and fits hardware to shared ports where there is room. Check the import message for any disconnected lines. The new routes may change efficiency and loads. Openings and valid manual waypoints stay in place. For saves older than v5 the import releases bends and passage choices buried under equipment. **Restore original fit** shows the example layout.

The automatic router minimises distance on the selected levels. You decide when to trade length for lighter supports or less crowding. A fixed line occupies space even when its machine is off. See the [running design notes](gamedesign.md) for trial results.

The hull, lift and usable spans are fixed. The starting equipment comes from the manifest in `ships/morrow_yard.gd`. The model simulates local source limits, power losses, cooling circuits, thermal trips, cabin air, mass, pitch correction and exhaust clearance. The reactor uses fictional, demand-driven rules. Each module connects to one chamber and the ship routes the line through available passages. The main drive and auxiliary generator are still single assemblies. Yard stores and refills are free. Carried fuel is finite. Refits are instant and there is no travel or campaign in this experiment.

Run `godot --headless --path . --script res://tests/test_yard.gd` to check the model and controls. See the [art notes](assets/derelict/README.md) for the editable hull.

## Archived experiment · The Derelict shift

Open `scenes/derelict_shift.tscn` in Godot 4.6 and press **F6** to revisit the earlier walkable prototype. Take Morrow from North Layup to Kite Yard under her own power. Her last engineer left notes in **Ship’s log**.

![Morrow making ahead slow on a backup generator in the former freight hold](docs/morrow-refit.png)

- Hover to read a station. Click to operate a remote station or send the engineer to a fitting on deck 03. Use **Power** and **Coolant** to follow the lines. **1–5** focus a deck. Scroll to zoom, middle-drag to pan, **F** to fit, **Tab** for names.
- **R** opens Refit. Drag gear between the outlined rooms or select an item and click where you want it. Right-click to offload while docked. Use the quay stores to bring it back. **Esc** cancels a preview. A move takes effect when you place the item.
- Try finding room for standby power while keeping your freight. The motor on the salvage rack can drive the pump or serve as an alternator. Drag it into a clear span to couple it to a starter turbine. Dismantling the set returns the motor. **Cut / patch** opens or closes a cable passage in a highlighted plate. Disconnect the main bank to test what the new route can carry.
- **E** switches between the cutaway and the walkable engine room. Use **WASD** or click to walk. **H** visits the trial desk. **T** toggles the thermal viewer once equipped. **Space** switches between normal and 4× time. **M** mutes audio.
- **J** pauses and opens the log. The current shift autosaves locally to `user://morrow_shift_v1.sav`. **Fresh start** asks for confirmation before replacing it.

This experiment tests whether a player can make a new use for existing space and hardware while diagnosing a working ship. The hold, water stores and quarters have movable contents. The other compartments have fixed footprints. Cable routing is automatic. The model tracks available power, cooling, thrust and open plates. It does not simulate decompression, structural loads, crew needs or a freight economy.

Run `godot --headless --path . --script res://tests/test_derelict.gd`. See the [art notes](assets/derelict/README.md) for the editable cutaway, replaceable sprites and Kenney’s CC0 tile atlas.

## First Thrust · build and connect a drive

Double-click **first-thrust.cmd** on Windows, or open `scenes/first_thrust.tscn` in Godot 4.6 and press **F6**. This separate experiment starts with a working 24 kW reactor and an unfinished drive. Both bays are editable. Sustain **12 kN for 24 simulated seconds** without reaching **100 °C**.

Press **F** for a closer view. Hover over parts and tools to learn their roles. Select tools with the mouse or **1–9**. Click to install, drag a fitted part to move it, or right-click to recover it. With **Cable** selected, drag through empty sockets to preview a route and release to install it. Press **Esc** to cancel. Gold dots indicate power and mint bars mark active drive stages. **Space** runs or stops a burn.

This fictional model uses a common reactor bus. Any productive pickup can supply the available output. Active drive rows share that power, and excess generation goes to a test load. Temperature and thrust follow the layout. After a trip, inspect the hot group before editing. Each edit starts a fresh cold test setup. Layouts last for the current session.

Run the checks with `godot --headless --path . --script res://tests/test_first_thrust.gd`.

## First Light · playable ship experiment

Double-click **first-light.cmd** on Windows, or open `scenes/first_light.tscn` in Godot 4.6 and press **F6**. F5 still runs the original console.

Get the salvage tug Finch moving. Hover over the cracked coil to read its condition, then click it with **Walk / fix** selected. The engineer walks over to repair it. The reactor sits beneath a walkable service grating. Click elsewhere on the deck or use **WASD** to walk. Scroll to zoom, middle-drag to pan, or press **F** to switch between the bay and the whole ship. **M** toggles footsteps.

Hover over a part to see its purpose and trace its connections. Drag a working part to an empty socket to preview power and heating changes. Release to send the engineer to pick it up and install it. A move only takes effect after delivery. **Esc** or walking away cancels the job and keeps the original layout.

Choose a tool with the mouse or **1–5**. Click an empty socket to install a part, right-click a working part to recover it, or press **Esc** to cancel travel. Each edge shared by a cell and a coil adds 4 kW and 4 heat per second. Adjacent cells, pipes and radiators share heat. Radiators fit along the top and bottom edges and each removes up to 8 heat per second.

Press **Space** or **Run load test** to try your design. Supply at least 24 kW for 24 simulated seconds without any cell reaching 100 °C. The test runs at triple speed. After a trip you can inspect the hot parts before editing. Each edit or new test starts cold. Passing triggers the departure view and holds the final readings.

This small fictional model is independent of the console simulation. Layouts last for the current session. To run its checks, use `godot --headless --path . --script res://tests/test_first_light.gd`.

## Original console prototype

A Godot prototype for exploring operating starships through their engineering systems. Kestrel and Tern start healthy and run continuously. Change a setting, follow its effects through connected equipment, and restore the ship to normal operation.

The overview presents eight ship systems: Reactor, Power, Propulsion, Cooling, Life support, Radiation protection, Sensors, and Hull & compartments. **Power** and **Cooling** have detailed operating workspaces. **Connections** shows the whole ship's electrical and cooling relationships and opens equipment in the matching workspace. The other departments open a local equipment/connection view with the same inspector and any available controls; they do not yet have the same depth of simulation.

## Play

On this Windows checkout, double-click **play.cmd**. It uses the portable Godot engine in `.tools/godot/`, when available, or `godot.exe` / `godot4.exe` on your PATH.

For a fresh checkout:

1. Download the **standard edition of Godot 4.6** from [the official archive](https://godotengine.org/download/archive/4.6-stable/). No .NET SDK or Python is required.
2. Open Godot's project manager, choose **Import**, and select `project.godot` in this folder.
3. Open the project and press **F5** (Run Project).

The project uses the Compatibility renderer. The portable engine is a local convenience and is not tracked by Git.

## Explore the ship

- Use the **Ship** selector at the top to switch between **Kestrel** and **Tern**. Each keeps its settings, operating state, and pause state for this session; only the selected ship advances. Switching returns to its overview.
- The sidebar contains **Ship overview**, **Connections**, **Power**, and **Cooling**. Open other departments from their overview cards. **Reactor**, for example, selects the reactor and exposes its controls immediately.
- Open **Connections** to trace the full network. Its **Power** layer shows the reactor, intermediate buses, engines, pumps, and service loads. Its **Cooling** layer shows circulation and heat transfer, including the reactor, exchanger, shared coolant, engines, and radiator. Clicking a component opens it in the layer's operating workspace; **Back** restores the map and its focus.
- Select equipment in the diagram to see operating controls on its selected block and in the inspector. Both control the same machinery and show committed settings.
- Ordinary equipment selection and dependency links keep the current view. Selecting pump B in Power does not send you to Cooling. The inspector's explicit **Power** and **Cooling** shortcuts retain the selected equipment while changing networks. **Connections ↗** opens the whole-ship map with that equipment highlighted.
- Compact endpoints expose engines in the operating Power schematic and the reactor in Cooling. Their labelled destination links open the related operating workspace without issuing a machinery command.
- The workspace equipment list also opens equipment that has no schematic placement or connections.
- Use the breadcrumbs or **Back** to move between the overview, workspaces, and equipment.
- Follow **Connected equipment** links to inspect dependencies in place. A cooling problem may originate in an electrical feeder, whose controls are available in the same inspector.
- Supported pumps show routine maintenance actions in the inspector. Expand **Service history & reliability** for charts, operating history, and the worn-pump sandbox action.
- **Pause** freezes the simulation and operating controls so you can examine the current state. Resume to continue.
- **Reset ship** restores the selected ship's healthy starting configuration. The other ship keeps its state. Closing the app ends both sessions.

Press **P** to pause or resume. **Escape** leaves bypass editing or collapses expanded service details first; otherwise it goes back.

There is no countdown, win condition, or loss screen. Leaving the initial controls alone keeps the ship running normally. Equipment performance and recovery evolve over time as you experiment.

The connection map distinguishes electrical supply, coolant circulation, heat transfer, and fitted bypasses. Inactive physical connections remain visible. Direction markers describe the authored connection relationship; heat can reverse as temperatures change. Life support currently has an electrical load only, so it appears in Power without an invented connection to the exchanger. Its map entry opens read-only power telemetry. The shared coolant similarly exposes its own temperature without adding a control that the model does not have.

| Ship | Engines at cruise | Buses / pumps | Cruise draw / capacity |
| --- | --- | --- | --- |
| Kestrel | One at 30% | 4 / 2 | 152 / 200 kW |
| Tern, a twin-engine utility ship | Two at 20% each | 5 / 3 | 144 / 220 kW |

## Controls currently modeled

### Power

The reactor automatically supplies the demand it can meet, up to its configured capacity limit. That limit is available capacity, not a command to generate a fixed amount of power.

Kestrel's main and auxiliary buses have breaker controls. Each pump also has a dedicated feeder breaker, so isolating pump A leaves the main bus and its other loads connected. The auxiliary bus has a total power limit shared by its loads. Its healthy demand is **30 kW**: **18 kW** of base loads plus **12 kW** for cooling pump B. The normal auxiliary limit is **40 kW**.

A selected pump exposes its flow request and upstream feeder breaker together. Kestrel's pumps also expose their primary coolant valves. **Zero requested flow**, **electrical isolation**, and **coolant isolation** are separate actions. Their controls are available on the selected diagram block and in the inspector, including while viewing Cooling.

Tern has a shared distribution trunk and separate port and starboard drive buses. Each drive includes a dedicated pump feeder: opening that feeder cuts its coolant pump's power while leaving the engine's electrical feed connected.

Tern's core pump uses the shared main trunk. Its supply control names that trunk and marks it as shared: opening it disconnects every downstream load, including both drives.

### Cooling

Kestrel's pump A normally runs at a flow setting of **24 L/s**, and pump B at **30 L/s**. Their delivered flow depends on available electrical power as well as the requested setting. Radiator deployment starts at **100%**.

Pump A normally circulates coolant through the core exchanger and shared radiator. Stopping it prevents active heat rejection unless a bypass supplies that circuit. Temperatures respond to the heat still being produced.

Kestrel's main-engine inspector in Cooling includes an engine command, initially **30%**. Actual engine performance is constrained by the cooling it receives. Power, flow, temperatures, and engine output provide different views of the same dependencies.

Tern's three pumps each start at **20 L/s**. The port and starboard pumps serve their own engines, initially at **20%** thrust each. The core pump serves the reactor exchanger and shared radiator. Both engines reject heat into the shared coolant reservoir.

Temperature readings include their current rate of change in °C/min. Heat exchangers show the temperatures of both connected thermal masses. A temperature advisory reports the measurement, trend, and amount above the configured advisory level; changing that level does not change the simulation's heat flow or equipment output.

## Kestrel experiment

1. Open **Power** and select the **auxiliary bus**. Observe its normal 30 kW demand against a 40 kW limit.
2. Lower its limit to **24 kW**. The 18 kW base load leaves only **6 kW** for pump B, half of its normal 12 kW supply.
3. Select **pump B** in the Power diagram or follow the feeder's equipment link. Its inspector stays in Power, and flow settles from **30** toward **15**. Open **Cooling** to see the full cooling network.
4. Inspect the **main engine**. With its command still at 30%, reduced cooling limits its delivered output toward **15%**.
5. Restore the auxiliary bus limit to **40 kW** and watch the pump and engine recover gradually.

This is a way to learn the ship through cause and effect: the reduced engine output originates at a power-distribution setting. You can also change pump settings, radiator deployment, reactor capacity, or breakers and observe the resulting readings.

These are simplified gameplay relationships, not a real electrical or thermal engineering solver.

## Install a coolant bypass on Kestrel

Kestrel carries one reusable **24 L/s bypass kit**, initially uninstalled. Open **Cooling → Install / inspect bypass** to select service couplings on the live schematic. The connection uses the right-hand inspector, leaving equipment and flow visible throughout planning, fitting, and operation.

Try keeping the core cool while repairing pump A:

1. Optionally select **Pump A**, expand **Service history & reliability**, and choose **Try worn-pump condition** to create a repair need. Collapse the details when finished.
2. Choose **Install / inspect bypass**, click pump B's **Outlet coupling**, then the heat exchanger's **Circuit coupling** for the core/radiator circuit. An amber proposed route appears. The connection inspector also provides endpoint selectors for keyboard use.
3. Select A and B in turn. Use their **Feeder** controls to open **Pump A feed** and **Pump B feed**, and close each **Primary coolant valve**. These controls work directly on the blocks or in the inspector. The main and auxiliary buses can stay on. Installation briefly interrupts both pumps, including engine cooling.
4. Click **Proposed bypass · inspect / fit** to return to the connection inspector and choose **Install kit**. Its prerequisites explain any missing isolation. After 10 simulated seconds, the kit is fitted with its bypass valve closed. Installation and pump repair share one work station.
5. Open B's primary coolant valve, then select the bypass badge and choose **Open bypass valve**. Leave A's primary valve closed. Select B, reconnect its feeder, and raise its flow request to **40 L/s**.
6. At full diversion, B supplies **24 L/s** to the core/radiator circuit and **16 L/s** to its engine circuit. The engine settles at **16%** instead of its requested 30%. The exchanger and radiator share one circulation flow; they do not each consume another 24 L/s.
7. Select A and use its inline **Field patch** or **Replace wear parts** action. A stays electrically isolated with its primary valve closed while B supplies cooling. Work progress and the functioning network remain visible; life support stays powered.
8. After replacement, select the bypass badge and close its valve. Reopen A's primary valve, reconnect **Pump A feed**, and return B's request to **30 L/s**. The normal 152 kW cruise point recovers. A temporary patch leaves A at 85% efficiency: its 24 L/s request delivers 20.4 L/s, so allow for that reduced cooling before ending backup operation.
9. The fitted kit can stay closed for another emergency. To remove it, isolate both pumps and close both primary valves again, then select the bypass badge and choose **Remove & recover kit**. After 10 seconds, the kit returns to inventory. Restore the primary valves and feeders afterward.

Requested diversion, actual delivery, and each circuit's remaining flow are shown together. A worn or underpowered donor delivers less, and diverting more flow leaves less for its own circuit. The kit enforces its rating; there is no overload override or trip model yet. Click a fitted bypass line or its badge to inspect the connection. Green schematic lines and equipment links follow the installed connection, including after switching away from and back to the ship.

The kit represents paired supply/return connections and isolation fittings. This first version models circulation budgets and safe work states, without pipe pressure, drainage, or coolant inventory. Installation choices and work are retained for this app session; reset restores the uninstalled kit.

## Tern experiment

1. Choose **Ship: Tern**, open **Cooling**, and select **Port pump**.
2. Use its **Feeder** control on the selected block or inspector to isolate the pump. The port engine's electrical branch remains connected.
3. Watch the adjacent **Port engine** lose thrust as cooling stops. The starboard engine continues at 20%. Select either engine to inspect it without leaving Cooling.
4. Select the port pump and reconnect its feeder. Watch the pump and engine recover gradually to cruise.
5. Repeat with **Starboard pump** to test the other branch. The same feeder breakers can also be selected and operated in Power.

For a shared-system experiment, reduce the utility reactor's capacity to **100 kW**. Services and pumps retain priority; the port engine receives enough power for 18% thrust and the starboard engine stops. Reset ship restores healthy cruise. Closing the shared radiator instead warms both engines and the common coolant.

## Pump service life and maintenance

Equipment keeps an operating-hour counter. Pumps also have an authored reference service life and a separate, load-weighted wear-part service age. Tern's pumps begin with 1,000 operating hours against a 10,000-hour reference rating; they still start at full efficiency. Normal cruising does not require repeated maintenance clicks.

Select a pump and expand **Service history & reliability** in its inspector to compare estimated failure rate and expected flow efficiency against service age. Routine repair actions are available above those details; no separate maintenance screen is required. The bathtub curve represents failure risk per operating hour; the performance chart has normal, degraded, and severe-loss bands. These are illustrative gameplay curves, not manufacturer predictions, confidence intervals, or guaranteed expiry dates. The current-age marker follows equivalent wear-part hours: heavy operation ages them faster than the actual clock. Replacing them does not erase the assembly's lifetime running hours.

Try this on Tern:

1. Open **Cooling → Port pump**, expand **Service history & reliability**, and choose **Try worn-pump condition**. This explicit sandbox action gives the pump a worn service history immediately. Collapse the details to return to the compact repair controls.
2. Compare nominal requested flow, delivered flow, electrical draw, and port-engine output. The starboard drive continues operating normally. Raising the pump request can compensate for wear, at the cost of more power and faster wear.
3. Isolate **Port pump feed** with the selected pump's **Feeder** control. Selection stays on the pump in Cooling. A zero flow request or lack of spare reactor capacity is not electrical isolation.
4. Use the inspector's **Field patch** or **Replace wear parts** action. The ship has three patch kits and two replacement spares, with one maintenance job at a time. Its progress is visible alongside the network.
5. A patch takes 10 simulated seconds and provides limited capability for 100 operating hours. Replacing wear parts takes 30 simulated seconds, restores efficiency, and resets wear-part age. Supplies are spent when work starts; cancelling does not refund them.
6. Close the feeder after work finishes and observe the pump and engine recover. The other drive remains available throughout the repair.

Reconnecting a pump during maintenance holds the job and keeps the pump unavailable until isolation is restored. On Kestrel, maintenance also requires the pump's primary coolant valve closed and any bypass it supplies closed; an incoming bypass from the other pump can keep its circuit running. Pause freezes work; an unselected ship's work remains parked. Reset restores its authored history, machinery, and supplies. Current sessions are not saved when the app closes.

Failures are repeatable for the same authored seed and operating history. Their probability accumulates with operating time and the age-dependent hazard; a failed pump needs replacement. A temporary patch improves output but does not rejuvenate its worn parts or remove their failure risk.

The lifetime distinction is inspired by [bearing life ratings](https://www.jtekt.co.jp/products/bearing/en/support/bearing-knowledge/5-2000.html) and [NIST's explanation of the bathtub failure-rate curve](https://www.itl.nist.gov/div898/handbook/apr/section1/apr124.htm). The values and repair durations here are authored for play. Tern demonstrates independent propulsion branches; Kestrel demonstrates installing a shared-capacity coolant bypass. Electrical crossfeeds, pressure, and conserved coolant inventory remain future extensions.

## How the prototype is built

- `scenes/main.tscn` is the starting scene.
- `ships/kestrel.tres` defines Kestrel's equipment, assemblies, connections, initial settings, views, and schematic layouts.
- `ships/tern.tres` defines Tern using the same equipment types and domain models. `scripts/ship_catalog.gd` lists the selectable definitions.
- `scripts/definitions/` contains the Resource schemas for reusable component types, component instances, assemblies, typed connections, and ships.
- `scripts/ship_simulation.gd` creates independent runtime state from a ship definition and advances its machinery in fixed 0.1-second steps. It owns command validation and physical calculations.
- `scripts/simulation/maintenance_model.gd` owns operating history, pump wear and failure risk, repair supplies, and maintenance jobs.
- `scripts/simulation/coolant_bypass.gd` owns circuit isolation, the installed route, finite flow allocation, kit inventory, and installation/removal work. `scripts/presentation/coolant_bypass_panel.gd` presents its controls and prerequisites.
- `scripts/presentation/ship_presenter.gd` turns numerical runtime readings into labels, status explanations, conditions, and dependency links.
- `scripts/presentation/connection_map.gd` lays out the complete runtime graph by domain, including read-only service loads and shared coolant. It emits inspection requests; it never commands or advances equipment.
- `scripts/presentation/equipment_controls.gd` supplies the same addressed controls to selected schematic blocks and inspectors. `maintenance_panel.gd` is an inline repair section with expandable history/charts; `coolant_bypass_panel.gd` is the connection inspector.
- `scripts/main.gd` builds the interface from the ship's view and equipment metadata. Controls send addressed commands; they do not directly change physical state.
- `tests/test_simulation.gd` checks the simulation rules.
- `tests/test_interface.gd` exercises scene navigation and control connections.
- `tests/test_architecture.gd` checks definition validation, runtime isolation, fixed-step behavior, and renamed/reordered copies of Kestrel.
- `tests/test_control_validation.gd` checks authored operating ranges, labels, and safe zero settings.
- `tests/test_power_ramp.gd` checks allocation diagnostics when pumps ramp after their engines; `tests/test_cooling_diagnostics.gd` checks diagnosis across multiple coolant supplies. The test suites share detached ship fixtures from `tests/ship_fixtures.gd`.
- `tests/test_thermal_connections.gd` checks thermal connection readings and schematic activity for exposed reservoirs, multiple inlets, and stopped or reversed heat transfer.
- `tests/test_tern.gd` checks sustained healthy cruise and the two independent propulsion branches. `tests/test_ship_selection.gd` exercises selection, retained sessions, both ships' navigation, and the Tern experiment through the console.
- `tests/test_maintenance.gd` checks lifetime accounting, wear, repair safety, and repeatable failures. `tests/test_maintenance_interface.gd` exercises inline repair, expanded service-life details, and narrow chart/value layouts.
- `tests/test_coolant_bypass.gd` checks installation, isolation, shared flow, donor limits, job conflicts, restoration, inventory, and independent runtime state. `tests/test_bypass_interface.gd` performs the complete pump A/B repair loop through the player controls and checks live schematic links.
- `tests/test_console_consistency.gd` checks direct department inspection, selection without view changes, synchronized node/inspector controls, input handling, and equipment/control geometry on both ships.
- `tests/test_connection_map_model.gd` checks domain-aware network data and navigation, including renamed definitions and changing bypass topology. `tests/test_connection_navigation.gd` checks pointer/keyboard map navigation, Back context, read-only telemetry, live connection activity, and both ships' map geometry.

### Components, ports, and assemblies

A component type defines its behavior, parameters, controls, and typed ports. A component instance gives that type a stable ID, a name, parameter overrides, and initial settings/state. Each runtime copies that data, so two simulations using the same authored ship do not share mutable machinery state.

Connections join compatible output and input ports in one of three domains:

| Domain | What the connection carries |
| --- | --- |
| Power | Electrical supply and allocated demand, subject to source and bus limits. |
| Coolant | A pump's circulation capability available to connected equipment. |
| Thermal | Heat transferred between equipment, coolant storage, and heat rejection. |

Assemblies group equipment and expose named ports that resolve to internal components, including through nested assemblies. Equipment inspection follows the resolved connections. Definitions are validated before a runtime can operate; duplicate IDs, missing endpoints, incompatible ports, and unsupported cycles are rejected.

Controls address a component ID and control ID, such as an auxiliary bus's `limit`. Accepted commands are queued and applied at the next simulation step. Invalid values and commands submitted while paused are rejected. Inspectors show committed readings rather than treating a requested setting as an instantaneous physical result.

The electrical solver currently supports radial distribution with one power input per consumer. Load priority is authored data; equal priorities are ordered by stable component ID. It does not simulate electrical loops or crossfeeds. Coolant connections describe circulation capability, not pipe pressure or a conserved fluid inventory. Ships can opt into authored coolant circuits and service couplings: runtime bypasses divide a donor's available circulation between circuits without modifying the ship Resource. Thermal behavior is a simplified heat-storage and transfer model. The battery remains an isolated reference component, and the summary departments are not detailed environmental simulations.

**Kestrel and Tern are playable ship definitions.** Tern adds equipment and topology entirely as data: five nested buses, three pumps, two engines, and a shared thermal plant. It required no changes to equipment behaviors, network solvers, or the presenter. The shared console adds a catalog-driven selector and retains independent runtimes for the selected ships.

Start in a ship's `.tres` file to change equipment configuration or connections, in component type parameters to tune behavior, and in the presenter/interface to change how readings are explained. Register additional playable definitions in `ship_catalog.gd`. The shared API is documented in [the component contract](docs/component-contract.md).

The older `tracer.py` and `fact-mod-example/` remain as earlier experiments and are not used by this Godot prototype.

## Run checks

With Godot on your PATH:

```powershell
godot --headless --path . --script tests/test_simulation.gd
godot --headless --path . --script tests/test_architecture.gd
godot --headless --path . --script tests/test_control_validation.gd
godot --headless --path . --script tests/test_power_ramp.gd
godot --headless --path . --script tests/test_cooling_diagnostics.gd
godot --headless --path . --script tests/test_thermal_connections.gd
godot --headless --path . --script tests/test_tern.gd
godot --headless --path . --script tests/test_ship_selection.gd
godot --headless --path . --script tests/test_maintenance.gd
godot --headless --path . --script tests/test_maintenance_interface.gd
godot --headless --path . --script tests/test_coolant_bypass.gd
godot --headless --path . --script tests/test_bypass_interface.gd
godot --headless --path . --script tests/test_interface.gd
godot --headless --path . --script tests/test_console_consistency.gd
godot --headless --path . --script tests/test_connection_map_model.gd
godot --headless --path . --script tests/test_connection_navigation.gd
godot --headless --path . --quit-after 3
```

Or use this checkout's portable runtime:

```powershell
& ./.tools/godot/Godot_v4.6-stable_win64_console.exe --headless --path . --script tests/test_simulation.gd
```

A successful test run exits with code 0. Checks cover stable operation, equipment dependencies, reduced supply and recovery, pause, reset, interface interaction, component isolation, definition validation, and power accounting.
