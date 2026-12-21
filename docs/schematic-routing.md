# Morrow · Routing the equipment schematic

**Design direction for the next playable experiment.** The [Pump 12 study](pump-routing.html) is a standalone mockup with a paused Open Yard snapshot and the routing code embedded. Open it locally in a browser. The in-game inspector has yet to adopt these rules.

**Player goal** — Follow a connection forwards or backwards, recognise a branch and find the way back after a refit. Preserve the player's mental map even when a cable has to cross another system.

## What stays fixed

- The ship simulation owns equipment, sockets, connections, flow, losses and physical route lengths. Calculate drawing positions separately. A schematic shortcut must never change a tray, a waypoint, a save or a simulation result.
- Give each machine one stable location on a coarse grid, including when a trace loops back. Use the same layout in the inspector and expanded view. Pan the window when necessary. Keep navigation history separate from flow direction.
- Keep positions and cable paths through selection, changing load, idle flow, a trip and recovery. Change the indications in place. Only a topology edit calls for another routing pass.
- Show actual port endpoints. Every wire remains traceable in either direction. Use an arch and a gap at a crossing. Only a real connection may appear to join. Keep arrows, port labels and off-screen destinations clear at compact size.

## After a wiring edit

1. Preserve the current selection and both ends of the edited run. Keep all other positions and unaffected lines fixed for the first pass.
2. Try free cells for new equipment. Route between machines on finer tracks than the placement grid. Include angled exits and approaches, offsets within the gaps, and straight runs with few turns.
3. Reject overlaps, ambiguous junctions, repeated crossings of the same pair, self-intersections and routes that hide a machine, label, port or direction marker. Check clearance in the compact view as well as the overview.
4. Prefer routes that make progress towards the destination. Charge for bends, backtracking, perimeter travel and length. Allow isolated, near-perpendicular bridges. Charge more for shallow angles, clustered bridges and crossings near a bend or socket. A small reduction in length rarely warrants several extra bridges.
5. If the result is hard to trace, retry nearby lines before moving machines. If still necessary, test a one-machine shift, a short chain of adjacent shifts, then more canvas. Prefer preserving the player's landmarks. Show what moved. Avoid rebuilding the whole diagram.
6. Compare how many old paths changed as well as how many machines moved. A one-cell shift can send several old connections around the perimeter. Keep a stable tie-break so identical inputs produce the same choice.

These are design priorities. The numerical weights, clearance thresholds and search limits in the mockup are experimental. It tests a single long line with the other paths pinned. The full edit sequence and readability still need playtesting.

## Reference case · Panel 30 output C to Pump 12

Use the **Move two** refit at +60 s in the linked study. Panel 31 sits at D3 between Pickup 20 and Panel 23. Panel 29 is at E2 and Helm 01 at F2. Hold all 24 machine positions and the other 29 cable paths fixed. Switch routes with the arrow keys. Use **Old path** to overlay the previous balanced run, **Inspect 31** to check the middle and **Trace 30 → 12** to inspect the source.

| Route | Grid cells | Pump bridges | Crossings with Panel 29 lines |
| --- | ---: | ---: | ---: |
| Previous balanced | 7.71 | 2 | 0 |
| Previous allow freely | 7.00 | 5 | 3 |
| Revised through centre | 6.11 | 4 | 3 |
| Revised preferred | 6.09 | 3 | 0 |

**Observed** — Rescoring the old candidate shapes alone kept the 7.71-cell detour. Allowing angled departures and finer lanes shortened the drawing by 21%. The preferred path runs between Main drive 08 and Pump 09, bridges the Manifold 24 to Pump 09 line and heads north. It keeps the two earlier crossings with Chamber 10 lines. The physical cable remains 34.85 m and the pump receives 3.50 kW throughout.

**Design judgment** — The 0.02-cell difference between the two revised paths is negligible. Prefer the one that keeps the middle clear. Watch the three closely spaced departures at Panel 30. A player might still mistake the pump feed for the drive feed.

## Next playable check

Start with a read-only schematic inside the existing inspector. Keep current equipment status, demand, load, limits, actions and shortcuts available. Use the running ship and preserve the existing physical editor.

- Follow Pickup 20 → Panel 31 → Panel 23 → Panel 30 → Pump 12 on the refitted ship. Return via the same ports and via history. At the Manifold 24 crossing, ask which machine actually supplies Pump 12.
- Follow the original loop from Panel 23 through Main drive 08, Manifold 24 and Pump 09 back to Panel 23. Continue to Panel 29 and Generator 03. Verify repeated visits reuse equipment positions and Back retraces visits in order.
- Interrupt a trace with a selection change or a supply loss. Verify the player can resume, distinguish a wired idle line from a disconnection and inspect the effect without losing their place.
- Reject a regression if a bridge acts like a junction, an endpoint becomes unreachable, a status change rearranges the map or the schematic changes the simulation. Observe wrong turns, unnecessary expansion and attempts to pan back to a lost landmark. Try another crowded ship before fixing the routing weights.
