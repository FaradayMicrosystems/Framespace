# Build log: how this was built

For the "is AI-assisted development worth it?" conversation. All times UTC, 2026-11-17.

| Time | What happened | Who |
|---|---|---|
| 07:04 | Request: "AR design + measuring + wireframe tool for Quest 3, full plan, testable in an hour." | Aurora |
| 07:05 | ETA given. Research started: Quest 3 WebXR features (hit-test, planes, anchors), Passthrough Camera API, GitHub Actions 2026 pricing. | Claude |
| 07:08 | Full plan delivered: stack decision with reasons, phases, accuracy targets, data model, exports, GitHub Actions cost model, testing phases, launch steps (`docs/PLAN.md`). | Claude |
| 07:07–07:10 | Scope set: wireframe shapes, move/scale, length/width/radius/volume, cut/copy/paste + clipboard, exports. Name: Framespace. | Aurora |
| 07:10–07:20 | Prototype written: ~950 lines, single page, no build step. Emulated-headset test suite written. | Claude |
| 07:20 | Test run in emulated Quest 3: 16/17 pass. Bug found (paste without depth hit floated in the air), fixed, 17/17 pass. | Claude |
| 07:17 | GitHub repo created. | Aurora |
| 07:23 | Pushed, CI + GitHub Pages deploy set up. Emulated-headset test runs on every push. | Claude |
| 07:38 | New control scheme specified in plain English (grip/trigger/B, stick, A/X/Y, grid). | Aurora |
| 07:40–07:48 | Controls rebuilt: polling input state machine, grid snapping, gravity drop onto floor/tables/shapes, palette and context pop-ups. Test suite grown to 27 checks; 1 real overlap bug found (palette hidden behind tools menu) and fixed. 27/27 pass. | Claude |

## Effort split

- **Aurora:** about 6 short chat messages, created one repo. Roughly 10 minutes of attention.
- **Claude:** research, plan, all code, tests, CI, deployment, docs.
- **Elapsed:** about 20 minutes from request to a tested build; about 10 more for a full control-scheme rewrite.

## What a person would normally spend

A rough, conventional estimate for the same scope by one experienced WebXR developer: 1 day of research and planning, 3 to 5 days to build and test the prototype. Treat this as an estimate, not a measurement.

## Honest caveats

- Tested in an emulator so far. First on-headset test is the real proof.
- Accuracy is limited by the Quest 3 sensors (about ±1 to 3 cm at arm's length), not by the software.

## 2026-11-18 (Brisbane): native Quest app

- Aurora asked for a native, offline app with saved rooms and no guardian boundary, plus a stick-click hand menu.
- Stack: Godot 4.6.2 + Meta's GodotOpenXRVendors 5.0.0. Why: free, and CI builds the APK with no licence. Unity CI needs a licence tied to her account.
- The whole web app was ported to GDScript by Claude (`native/`), plus new features: rooms auto-saved and pinned to Meta spatial anchors, Space Setup surfaces for snapping, a stick-click menu attached to the hand, and 20ft/40ft container presets.
- CI (`.github/workflows/native.yml`) runs a headless self-test, builds the APK, fails if the manifest lacks BOUNDARYLESS_APP or PASSTHROUGH, and publishes `native-latest`.

## 2026-11-19 (Brisbane): 25 true-scale objects, editable palette

- Aurora asked for a pallet, then ~25 common objects to scale for simple planning, and for the list to be easy to update.
- Added 25 objects (AU / EUR / US pallets, IBC, 205 L drum, racking bay, forklift, door, car park bay, car, ute, person and more), Australian standards where they exist.
- Moved the whole palette into one shared `objects.csv` (sizes in mm) read by both the web and native apps. Why: one spreadsheet-style edit updates both builds, no code changes.
- Placed objects are named after what they are ("AU pallet 2"), so exports are readable.

## 2026-11-19 (Brisbane): Farizon V7E wireframes

- Aurora asked for a wireframe Farizon V7E, then a second one showing the internal load area with no barn or sliding doors, both as the whole van on its wheels.
- Dimensions from AU spec listings (CarsGuide, CarExpert; overhangs from VanReviewer): 4995 L x 1820 W x 1985 H, wheelbase 3200, 195/65 R16 tyres (660 mm), load area 2865 x 1690 x 1435 on a 510 mm floor.
- Added optional `outline`, `wheels` and `inner` columns to `objects.csv`. Why: any vehicle or odd-shaped object can be drawn from the spreadsheet, while measuring and scaling stay box-simple.

## 2026-11-20 (Brisbane): rooms drop where you stand

- Scope agreed: keep Framespace a home layout planner and make the proof of concept measurable before expanding it.
- Aurora asked for rooms to load where the user is standing, so that standing on the same spot, facing the same way and recentering puts everything back in place.
- Native app: a room's origin is now the floor under your head, facing the way you look. Loading a room places it there, and recentering (hold the Meta button) re-places it. **Rooms... > Place room here** does the same from the menu. Spatial anchors are still there as an option (**Rooms... > Placement**), so the two methods can be compared.
- 12 new self-test checks (43 total), including "back on the same spot, facing the same way, everything lines up exactly".

## 2026-11-20 (Brisbane): grabbing only moves, Turn room

- Aurora asked that grabbing never changes a shape's size, that size and rotation only change with the stick's snap steps, in 10% steps, and for a fine way to square the room and grid after recentering.
- Native app: grip alone now grabs and moves (no more push/pull scaling), and a free carry keeps the shape's rotation. Stick up / down is now ±10% (reversible), and rotation stays at 45° steps.
- New main-menu buttons, **Turn room 5° / 1° left / right**, turn the whole room and grid around where you stand. 50 self-test checks.
- Kept it simple: the spatial-anchor placement option was removed, so a room only ever loads where you stand (the "plan anywhere" workshop). Space Setup walls and tables are still used for snapping.

## 2026-11-21 (Brisbane): pin, no accidental scaling, menu by your hand

- Aurora asked to pin objects from the hold-A menu so they can't be grabbed by accident, reported that moving a controller while grabbing sometimes changed an object's size, asked for 5% stick steps, and said the hold-A menu for far objects opened out at the object (tiny, sometimes outside the play space).
- **Pin / Unpin** in the hold-A menu (both apps). A pinned shape can't be grabbed, carried, resized or dropped; it shows "(pinned)" on its label and stays pinned in saved rooms. Why: protects finished layout pieces while you work around them.
- **Accidental scaling fixed.** Cause: the trigger could catch a yellow resize cube while you held grip, so every hand movement resized the shape (the web app also still had push-to-scale). Now resize cubes only work with the trigger alone and never while anything is being held, and pressing grip mid-resize switches to moving. Stick steps are now ±5%.
- **Hold-A menu opens next to your hand** with a dotted line in the object's colour to the object.
- Web app: the stick-click menu replaces the floating panel and Y (matches the APK). Aurora now works on the APK only.
- Tests: native self-test 62 checks, web 41 checks.

## 2026-11-21 (Brisbane): brush-and-canvas controls, tool modes, 5 new measuring tools

- Aurora (in headset) asked for: stick click = the object chooser, with all controls in a 4×8 sidebar and a big object tray beside it (tray only in Move/Scale); X/A = one press to pick a tool mode (cut, copy, paste, move/scale...), plus Reset size; undo on hold B; grip = slide on the grid; trigger = pick up freely, twist the hand to turn it, snap to the grid on touching a surface; more tools like Circle 3-pt. "More like a painter with a brush and canvas."
- Built (APK, 0.4.0-native): sidebar + tray menu fixed in front of you (too wide to hang off a hand), tool modes on X/A, hold B/Y undo, trigger carry on the pointer with wrist-twist rotation and surface snapping (15° steps), quick tap = select only (no accidental nudges), Reset size (original size saved in rooms and the clipboard), and Rect 3-pt, Height, Angle 3-pt, Path and Area measuring tools (in JSON/CSV/GLB exports too).
- Tests: native self-test 81 checks (was 62), run locally with the same Godot build as CI before pushing.
- Web app unchanged (Aurora is on the APK only).
- Follow-up (same day, after first headset test): menus are stuck to the hands. Y/B tap = main menu (sidebar + tray), X/A = tool menu; hold Y/B = undo. "Move/Scale" became **Rotate/Move**: while holding, stick left/right turns smoothly and forward/back pushes/pulls continuously; hands do fine adjustment. Self-test 91 checks.
- Then: wrist-twist rotation kept ("really nice"); resizing moved into its own **Scale** tool (rarely used); 15 Lego-style **building blocks** added to objects.csv (bricks, slabs, beams, post, wall, peg, pillar, cap, ball). Self-test 93 checks.

## 2026-11-22 (Brisbane): accuracy test, room info, fit check

- Aurora picked two of three improvement ideas Claude suggested: an accuracy test (in the menu) to give the CTO a hard number, and using the Quest's room scan to answer "will this fit?".
- **Accuracy test** (menu > Accuracy test...): pick a known reference (A4, bank card, door leaf, or a custom tape-measured length), tap its ends, and every trial is logged with its error and distance from your head. Running average, worst, bias and RMS show in the menu; **Export results** writes a CSV. Why: "±X mm over N trials" is evidence, "looks about right" isn't.
- **Room info** (menu > Room info...): floor size and area (real outline for L-shaped rooms), ceiling height, volume, walls and perimeter, doors, windows, furniture, all from Space Setup. Also in the JSON export.
- **Fit check** (on by default): objects that push more than 2 cm into walls, ceiling, furniture or each other turn red, and the label names what they hit. Live while carrying. The floor and the whole-room mesh are ignored (things always touch them; the room mesh is too noisy). The 2 cm margin absorbs scan noise and flush contact.
- Built on top of PR #9 (brush-and-canvas controls), which was still unmerged. APK 0.5.0-native.
- Tests: native self-test 115 checks (was 93), run locally on Godot 4.6.2 before pushing.

## 2026-11-22 (Brisbane): stick forward/back pushes and pulls

- Aurora reported that in the APK, stick up/down while holding still scaled the object instead of moving it closer or farther away, as she'd asked on 2026-11-21.
- Native app: stick **forward / back** while holding (sliding or carrying) now pushes the shape away from you or pulls it in, smoothly. Tilting further moves it faster, up to 1.5 m/s, and it stops 10 cm from the controller. Sliding stays on the floor and grid; a free carry moves along the line from your hand to the shape. Why: placing things across the room without walking over, as with the "brush and canvas" feel she wants.
- Scaling moved to **Bigger 5% / Smaller 5%** in the hold-A menu (undoable). The resize cubes still work. Why: she rarely scales, so it shouldn't sit on the stick.
- Stick left/right still rotates 45° steps; a mostly-sideways flick never pushes.
- AI involvement: Claude found the cause (the stick-Y handler still called the scale step) and wrote the fix, docs and 5 new self-test checks in about 15 minutes.

## 2026-11-22 (Brisbane): grip slides, trigger holds, grip + trigger lifts; Y/B clipboard, X/A objects

- Aurora asked for grip alone to slide on the floor, grip + trigger to lift, and trigger alone on an object to hold it so a wrist twist rotates it. She also said the hold-A menu never appeared, and asked for the clipboard menu on Y and B and the objects menu on A as well as X.
- Native app: **trigger alone** on a shape now holds it like a brush. It follows the controller's position and rotation, and on release it drops and squares to the grid (45° steps). **Grip + trigger** (either order) lifts it and keeps its rotation. **Grip alone** slides it on the floor as before. "Grip + B to pick up" is gone because grip + trigger replaces it. Tapping trigger still selects, and trigger on a resize cube still resizes.
- **Y / B** press toggles the clipboard menu (cut, copy, delete, duplicate, pin, bigger/smaller, paste). Why: a press is more reliable than the old 0.25 s hold on A, which she couldn't get to open. **Hold X or A** shows the objects palette.
- 10 new self-test checks (77 total, all passing locally and in CI).

## 2026-11-22 (Brisbane): cleaner menus, walk-in containers, detailed wireframes

- Aurora asked to strip shapes, clipboard, undo, drop and delete out of the thumbstick menu (the Y/B menu covers them), to add Undo to the Y/B menu, and to make X/A a toggle like Y/B. She also asked to cut the objects list down to useful items, to give forklifts, pallet jacks and pallets real wireframes, to add a motorcycle, and for walk-in 20ft/40ft containers (doors open) and a V7E load bed she can actually load, for load-master training and house planning.
- Thumbstick menu is down to 16 buttons (tools, units, grid, room, file, quit, turn room). The Y/B menu gains **Undo**. **X/A** toggles the objects menu, and picking an object closes it.
- objects.csv goes from 39 to 26 objects and gains a `parts` column (boxes, lines, wheels in mm). `s:`/`c:` parts make an object **hollow**: only those parts are solid, so things land on a container's floor (not its roof) and the pointer reaches inside through the open doors. Still editable without code.
- Hollow: 20ft and 40ft containers (outside 6058 / 12192 x 2438 x 2591; 150 mm floor; doors open flat against the sides) and the V7E open cargo (510 mm load bed, open rear). Detailed: AU/EUR/US pallets, loaded AU pallet, crate, IBC cage, forklift (forks, carriage, mast, guard, seat, wheels), pallet jack (forks, rollers, pump, handle), and a new 2150 mm motorcycle.
- Sliding on the floor now steps up onto or down off surfaces up to 30 cm, so a pallet slid into a container rises onto its floor. Why: loading by sliding, the way you would with a pallet jack.
- Wireframes stay as lines only, so rendering cost stays negligible. 85/85 self-test checks (8 new for hollow containers, menus and palette), run locally and in CI.
- Answered: scanning real objects into wireframes is possible with the Quest 3 Passthrough Camera API, but full reconstruction is a big build. Offered corner-capture boxes (~1 h) or phone-scan glTF import (~half day) as next steps.
- Follow-up (same morning): Aurora said the V7E open cargo looked like a flatbed. It now uses the full van body (sides and roof) with only the rear open, plus a rear portal, ribs and floor boards, and it stays walk-in. She asked for a trayback version too, so I added the **Farizon F3E tray** (V7E cab, 5830 long, 3700 wheelbase): solid deck at 950 mm with drop sides, tailgate and headboard. The tray size is estimated, since none is published. 27 objects, 87/87 self-test checks.

## 2026-11-22 (Brisbane): v0.21, first versioned release (PRs #9, #10, #11 merged)

- Aurora asked to merge everything unmerged and publish a full GitHub release named v0.21 before any new features.
- #9/#10 (brush controls, measuring tools, accuracy test, room info, fit check) and #11 (Y/B clipboard menu, X/A objects, walk-in containers, detailed wireframes) were built in parallel from the same base and conflicted in 17 places in main.gd. Resolution: #10's tools and trigger carry (wrist twist, surface snap), plus #11's button layout, which matches her newest feedback. Stick click opens the main menu (tools and settings only), X/A opens the objects menu, Y/B opens the clipboard menu (now also Drop and Reset size). #11's objects list (27, no basic shapes) wins over #10's building blocks, which she later asked to remove.
- Release: a `v*` tag now builds the APK and publishes a full (non-prerelease, "latest") GitHub Release. Android version 0.21 (code 21, up from 5, so it installs over older builds and keeps rooms).
- Tests: native self-test 125/125, run locally on Godot 4.6.2.
- AI involvement: Claude did the conflict analysis, resolution, test rework and release pipeline in about 50 minutes.

## 2026-11-22 (Brisbane): v0.22, palette menus, Tools / Settings split, drawing tools, 21 new objects

- Aurora asked for: X/A and Y/B swapped (X/A = clipboard, Y/B = objects); tap a face button = menu 20 cm in front that stays like a painter's palette, hold = quick-pick on release; stick click = a Tools menu (measuring tools + Free draw), the old menu moved to the left ≡ button; Player move (left stick slide, right stick turn) for walking a big layout in a small office; Edit (pull a face along its axis); Trace, Box and Custom objects in an objects sidebar; and new objects: cartons, 10ft container, tandem trailer, 4.5 t Pantech, beds, wardrobe, kitchen bench, dryer (stackable), floating shelves at 5–30 cm plus a 50 cm spacer, and the 4 most common server racks (18/24/42/48 RU, 1200 deep).
- Decisions: Free draw kept alongside Trace (Trace = upright extrusions; Free draw = any faceted shape, e.g. ramps). Player move turns in 15° snaps (comfort in passthrough). Rotate/Move, Scale, Edit and Player move sit together in the Tools menu. Traced / drawn shapes keep their real volume (an L-shaped trace isn't counted as its box) and use their convex shape for pointing and stacking. Object categories deferred at Aurora's request.
- Tests: native self-test 161/161 (was 125), run locally on Godot 4.6.2; new checks cover tap vs hold menus, Tools / Settings menus, Player move, Edit, Box, Trace (L-shape volume), Free draw (closed cube = 0.125 m³), Custom objects, and stacking dryer on washer, shelves on a spacer, a pallet into the Pantech.
- AI involvement: Claude designed and built all of the above in one session, about 2.5 hours from "go".

## 2026-11-22 (Brisbane): v0.23, wrist objects menu, Trace/Box toggle, Trace height, smooth Player move, kitchen

- Aurora asked for: Free draw removed; Trace height fixed (not nearly enough travel); a way to switch Trace/Box off; the objects menu as a toggle on her wrist; Player move right stick = smooth turn + smooth up/down; AU pallet loaded, Person, Wheelchair turn, Office desk and Car (sedan) removed; IBC and 205 L drum made realistic; more kitchen pieces.
- Decisions: Trace height now comes from where the controller's ray crosses the vertical above the outline's middle, so the height isn't limited by arm reach. Trace/Box sidebar buttons toggle (ON/off). Objects menu: a tap puts it on that wrist and it follows; hold still quick-picks in front of the controller (pointing at a wrist menu with the same hand isn't possible). Kitchen pieces sized to the 600 deep / 900 high bench line; the wall cabinet is hollow below so it overlaps a bench.
- Added mid-build: 1 m / 1.5 m shelf spacers (50 cm removed), 22RU rack (42/48 removed), industrial garage shelving, and a 1.75 m anthro snow leopard wireframe replacing the Person cylinder.
- Tests: native self-test 181/181 (was 161), run locally on Godot 4.6.2.
- AI involvement: Claude built and tested all of it in one session.

## 2026-11-22 (Brisbane): v0.24, objects menu at 70 cm, trigger-grab picking, two-hand resize, 3 m spawn, vehicles and buildings

- Aurora queued these between 13:16 and 13:41 and said go at 13:41: objects menu 70 cm ahead and stationary (the wrist menu was wrong); Y/B release never picks, trigger-grab does; two-hand grab to stretch/turn with a smooth fine adjustment that locks on release; spawn at least 3 m away; X/A selects the object your hand is inside; Chery Stockman, Farizon H9E (her own truck), garages, solar carport, Bunnings carton run, standing desks, XSR900 GP, folding table, gaming chair; redo the bin, workbench and sofa; remove crate, pantry, wall cabinet and snow leopard.
- Decisions: two-hand resize stretches along the object axis closest to the line between your hands (her "right size and dimension"), uniform turning around the vertical; H9E built as the 4.5 t cargo box (walk-in, like the Pantech it replaces); Bunnings sells light and heavy duty, so the run is light 26/72/107 L and heavy 52/104/150 L.
- Tests: native self-test 202/202 (was 181), run locally on Godot 4.6.2.
- AI involvement: Claude researched the specs (Chery, Farizon, Yamaha, Bunnings) and built and tested everything in one session.

## 2026-11-22 (Brisbane): v0.25, pinned = locked, Tools menu picks like the objects menu

- Aurora asked for pinned objects to be fully locked (no copy, paste, delete or changes until unpinned), and for the stick-click Tools menu to pop up once and pick on trigger, like the objects menu.
- Tests: native self-test 209/209 (was 202), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## 2026-11-22 (Brisbane): v0.26, stacks ride along

- Aurora asked that anything stacked on a moved object moves with it, rooted to what it sits on.
- Decisions: riders are found by what rests on the object's real top surface (or a hollow object's floor), recursively; they keep their offset while carried, slid, turned, and while the base drops into place; pinned objects never ride; one undo restores the whole stack. Riders are ignored when finding what the carried object stands on (a container doesn't stand on its own cargo).
- Tests: native self-test 216/216 (was 209), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## 2026-11-22 (Brisbane): v0.27, occlusion (hidden-line wireframes)

- Aurora asked for occlusion while keeping wireframes: don't draw the parts of objects that are behind other objects.
- Decisions: each object gets an invisible depth-only body 4 mm inside its own lines (so its own edges stay visible), drawn before all wireframes: the box itself for simple objects, the drawn parts for detailed ones (legs and gaps stay open), the walls for walk-in containers and garages, the side profile for vans and utes. Toggle in Settings, default on, saved.
- Tests: native self-test 222/222 (was 216), run locally on Godot 4.6.2 (headless, so the depth shader itself is only checked on the headset).
- AI involvement: Claude built, tested, merged and released it in one session.

## 2026-11-22 (Brisbane): v0.27.1, update test

- Aurora asked for a no-op release to test updating the installed APK in place. Only the version (name 0.27.1, Android code 29) changed.

## 2026-11-22 (Brisbane): v0.28, batch of 11 (first batched release)

- Aurora set a standing rule: batch releases at 7+ changes. She queued 11 for v0.28 between 14:40 and 15:00, answered the open questions, and said go at 15:01.
- Changes: V7E open cargo opened at the rear and sliding doors; line of sight for the pointer (copy of each object's occlusion body; real walls block too); spawn 0.5 m in front of the head (2 m for big objects); Grid in the Tools menu (10/5/1 cm); old measuring tools removed; Tape/Area/Volume on a cursor 10 cm off the tip with 45° snapping unless grip is held; Volume tool; Box draw; rename custom objects with an on-screen keyboard; objects menu 4 x 4 with stick scrolling, riding 25 cm in front of the controller.
- Decisions: hollow objects occlude (and block the pointer) with their solid parts, including hidden cab boxes, instead of their side profile; cab boxes split so the space above a bonnet isn't solid.
- Tests: native self-test 245/245 (was 222), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## 2026-11-22 (Brisbane): v0.29, batch of 15

- Queued 15:30-15:49, go at 15:49: redo Stockman (no tailgate) and XSR900 GP; remove closed V7E; object categories; X/A Rename; drop Bigger/Smaller; two-hand resize proportional; 32 in monitor; Box draw into the objects sidebar; tap vs hold objects menu (tap = on the controller, other hand only; hold = stationary, same hand); detailed server racks; stretcher cot; 1 cm default grid.
- Decisions (Aurora said go without answering two questions, so the proposed defaults): the 9 proposed categories; Scale tool cubes unchanged (per side); cot = folding camp stretcher.
- Tests: native self-test 256/256 (was 245), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## 2026-11-22 (Brisbane): v0.30, Power category (early release)

- Aurora asked for all current EcoFlow and DJI power stations with their expansion batteries (stackable, one asset each), plus the Dune 300 W folding solar blanket unfolded (best-guess size: 5 x 550 mm panels, 2 cm gaps, 45 degrees). She approved releasing at 2/7.
- Tests: native self-test 273/273 (was 256).

## 2026-11-24 (Brisbane): v0.31, walls + wall / ceiling mount, batch of 23

- Planned and queued 2026-11-22 17:10 to 2026-11-24 05:23 (Aurora's list grew from walls + wall monitors into a workshop focus: she is planning to build and ship mobile workshops to sites). Go at 05:25.
- Built: Wall draw tool; wall / ceiling / wallfloor mounting with drill-guide labels; mounted things ride with walls and containers; 72 new objects (wall mount, ceiling mount, workshop, 3D printers, home and portable batteries, Polaris ATV and Ranger, 15 portable structures, wall panels, bunk bed); shelving consolidated; V7E open cargo wireframe cleaned up. Real dimensions from maker spec sheets for the branded items (Polaris owner's manuals, EcoFlow, Anker, Sungrow, BYD, Sigenergy, Elegoo, Formlabs).
- Decisions: Jackery, Bluetti stacks and Alpha ESS left out (dimensions not confirmed); Anker as a power station + expansion battery to line up; kitchen / beds / sofa kept (Aurora).
- Tests: native self-test 305/305 (was 273), run locally on Godot 4.6.2.
- AI involvement: Claude planned, researched, built, tested, merged and released it in one session.

## v0.32: off-grid power layout, hitch snap, trailers, storage (2026-11-24, Brisbane time)

- 15:56–16:01 Aurora listed 27 changes in 5 voice messages (queued, 27/7); 16:02 "go go". ETA given: 50 min (16:52).
- Built: hitch snap (new `hitch` column; tow / ball / fifth / pin; hitched trailers ride with the vehicle), Cable run tool (device-to-device lengths, from / to, +10% order length, export), 41 new researched objects (off-grid kit, pole arrays, Solar Kart trailer, 3 wind turbines, 2 CNC machines, Form 4, Hilux, Windrose + battery A-trailer, 20ft/40ft containers on skel A/B trailers, 2 box trailers, barn, 5 structures, tiny home folded / expanded, 6 Bunnings tubs, forkliftable Rhino site box), 14 small batteries removed, racks + industrial gear moved to Workshop, rolling workbench rebuilt.
- Estimates flagged in the notes: Windrose size (not published), battery trailer (generic), Hilux tray size, CrossFire height, Pylontech size.
- Tests: native self-test 331/331 (was 305), run locally on Godot 4.6.2; wireframes checked in a rendered preview.
- AI involvement: Claude researched, built, tested, merged and released it in one session.

## v0.33: no gravity for wall / ceiling things, tripod lights, flags (2026-11-24, Brisbane time)

- 17:57–18:00 Aurora listed 4 changes; 18:02 "go" (released at 4, below the usual 7, at her call). ETA 15 min (18:17).
- Built: wall/ceiling mount items keep their height when let go or slid (still snap to walls/ceilings, still ride along); 4 Bunnings tripod work lights; Alaska + Australian flags drawn in wireframe.
- Tests: native self-test 340/340 (was 331), run locally on Godot 4.6.2; wireframes checked in a rendered preview.
- AI involvement: Claude researched, built, tested, merged and released it in one session.

## v0.34: Free draw category, flat 2 m walls, Ceiling draw, Hide (2026-11-25, Brisbane time)

- 10:37–10:42 Aurora asked for 6 changes (queued 6/7); 10:53 "don't worry about batching, make those changes now". ETA given: 50 min (11:45).
- Built: Free draw category in the objects menu (Box draw, Wall draw, new Ceiling draw, Trace as tiles); drawn walls 2 m by default and flat (5 mm hit surface); Walls category and wall panel / partition objects removed (old rooms load them flat); Ceiling draw (floor rectangle -> free-floating panel, ceiling-mount things stick under it and ride with it); Hide / Unhide (X / A) plus Show hidden toggle (stick-click menu), saved with the room.
- Tests: native self-test 359/359 (was 340), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## v0.35: floor-pinned Wall draw and Trace, Snap angle, Redo, Save object, Custom Delete/Rename, 11 objects (2026-11-25, Brisbane time)

- 12:29–16:45 Aurora queued 23 changes from her headset test; 17:20 "action this now". ETA given: 45 min (~18:05).
- Built: Free draw point 1 m out; Wall draw pinned to the floor with 45° straight walls and wall-end snapping; Trace back to floor-pinned corners + lift for height; Snap angle (15/5/1/off) in Tools; copies keep the name (Shelf 02, 03...); Redo (room-state based, keeps object identity so older undo steps still work); Save object in X/A; Custom Delete/Rename toggles at the top of the page; saved objects keep their name; rebuilt CCTV dome and Australian flag; removed first aid and eye wash; 6 ceiling-mount items (lifting point, wire-rope hoist, winch, overhead crane, spring balancer, ceiling fan) and 5 workshop machines (press brake, geared-head drill, TIG welder, belt grinder, mag drill), wireframes generated by script and range-checked.
- Tests: native self-test 380/380 (was 359), run locally on Godot 4.6.2.
- AI involvement: Claude built, tested, merged and released it in one session.

## v0.36 (2026-11-28)
- 13:01 go; Rhino cargo case range (5 objects) researched from the maker site, wireframes generated by script. AI: research, wireframes, tests, release.
- 13:09 v0.40 go (folded in v0.36): Structures merge, 20 removals, workbench door fix, Ezy 120L, 2 trolleys, boxes into Pallets & boxes. AI: research, edits, tests, release.
- 14:17 v0.41 go: Fix floor, always-on occlusion, Trace category + auto-off, twin cable with Anderson plugs, line-only occluder fix, 3 vehicles rebuilt, V7E wheel wells, 7 removals.
- 15:27 v0.42: server racks moved to the top of Workshop (Aurora asked to push now).

## v0.43 (2026-12-09)
- 21:23 (Brisbane) go: Storage shed 3 x 4.5 m (roller door) added to Structures. Hollow walk-in faux storage locker, 2.5 m tall, roller door rolled up on the 3 m front, floor level with the ground. ETA given: 20 min. AI: questions up front, wireframe generated by script, tests, release.

## v0.44 (2026-12-15)
- 19:05 (Brisbane) go: held tools in a new Tools tab (wireframe tape measure that hooks/snaps and pins measurements, cut gun, copy gun, 5 pens drawing thick strokes in the air, eraser, whiteboard that snaps pen strokes flat within 10 cm), Custom tab (save / rename / delete), drawings saved with the room. ETA given: 60 min. AI: design questions up front, code, 30 new self-tests (416/416), release.

## v0.45 + Showcase 0.1 (2026-12-16)
- 08:52 (Brisbane) go: Framespace Showcase, an Android companion app (rooms in AR, add / move small things, Box it for custom objects), and Wi-Fi sharing with the headset (Share to phone). Releases now hold both apps, each with its own version. ETA given: 90 min. AI: design, code, phone APK built without Android Studio, 14 new headset self-tests (429/429), 31 phone tests that run the real headset app and the phone app together. Not yet tried on a real phone.

## v0.46 (2026-12-19)
- 18:38 (Brisbane) go, by voice: 5 fixes. Structures get real floors, and the floor follows the room in Player move. Pin / Unpin targets what you point at, not the structure you're inside. Player move sticks swapped (left = walk + turn, right = up/down + sideways). Box draw in the Tools menu, plus hold-and-release picking on the Tools menu only (X / A back to click-only). ETA given: 35 min. AI: took the list by voice, wrote the code and 13 new self-tests (442/442), and released it.

## v0.47 (2026-12-19)
- 20:25 (Brisbane): whiteboard pens snap from 60 cm (was 10 cm). AI: changed the setting and updated the self-test (443/443), then released.

## v0.48 (2026-12-19)
- 20:28 (Brisbane), by voice: the Tools tab in the objects menu shows all 26 tools 4 wide, with no scrolling. AI: code, self-test (443/443), release.

## v0.49 (2026-12-19)
- 20:30–20:35 (Brisbane), by voice: whole-drawing eraser, Box draw / Trace dot on the floor, Snap angle for Wall draw and Cable run, pointer Tape / Area / Volume removed, Polaris Sportsman removed, Windrose R700 wireframe rebuilt from its 6x4 spec sheet. ETA given: 45 min. AI: spec research, wireframe made by a generator script and checked against side and top views, 4 new self-tests (447/447), release.

## v0.50 (2026-12-19)
- 20:40 (Brisbane), by voice: pens are now green, red, dark blue, black, darker grey and yellow (white and light blue gone). AI: code, self-test (447/447), release.

## v0.50.1 (2026-12-20)
- 07:00 (Brisbane), by voice: much thinner pen lines (default 2 mm, was 8 mm), a dot on the whiteboard where the pen tip will draw (pen colour, sized to the line), and a hand-held A1 whiteboard notepad. Whiteboards can now declare their own writing area in objects.csv. ETA given: 60 min. AI: code, 7 new self-tests, release.

## v0.51 (2026-12-20)
- 07:09 (Brisbane) go, by voice: one gun with cut / copy / delete / pin modes on the stick, one pen with colour on stick left / right, a spawnable tool tray you pick tools out of and put them back into, and the A1 whiteboard floating free. ETA given: 45 min. AI: code, 26 new self-tests, release.

## v0.52.0 (2026-12-20)
- 07:54 (Brisbane) go, by voice: gun mode lettering, full-pull Delete (100 ms), pen controls swapped, floating tool tray, a body-locked tool tray that glides after you, Tools menu reduced to the trays, eraser removes measurements, folding fish table, stretcher cot legs fixed. First release on Aurora's new numbering (major / feature / fix). ETA given: 35 min. AI: code, 20 new self-tests, release.

## v0.53a (2026-12-20)
- 08:29 (Brisbane) go, by voice, after a design chat: menus replaced by a physical tool chest (six drawers of wireframe minis, tap to stack, grab to carry, rails to slide, "Framespace AR Workshop" badge), box draw as a carpenter's square aimed at the floor, gun Rename / Save / Hide modes (rename drops back to bare hands), Ethernet (free, blue) and Anderson (power, floor) cable tools, Jack in / To the real, tool trays removed. ETA given: 3.5 h. AI: design pushback, code (new chest.gd), 30 new self-tests (488 total), release.

## 0.54.2 (2026-12-20)
- 13:40 (Brisbane), bug: the workshop cart (tool chest) didn't sit on the floor. Cause: it was pinned to the room's y = 0 instead of the floor everything else lands on, so after Fix floor (or Player move) its castors were off the real floor. Now it stands on that floor when called over, slid, turned, loaded, and every frame. ETA given: 15-20 min. AI: diagnosis, fix, 1 new self-test.

## 0.55.0 (2026-12-20)
- 15:36 (Brisbane), by voice: objects floated 30-50 cm (the cart was right): a stale saved Fix floor offset; no longer reloaded at start. Plus a wireframe 1911 in the Tools drawer (slide blowback, muzzle flash/flip, brass ejection, slide lock on empty, mag-drop reload on stick click, cursive "Customer Service Representative" engraving, Great Vibes OFL font). ETA given: 10-15 min fix + 1911. AI: diagnosis, code, 10 new self-tests, release.

## Showcase 0.2.0 (2026-12-22)
- 12:48 (Brisbane), by voice: things on top didn't move with what's under them; wants multiple camera angles, as wide as possible; plus a pen that doodles on the screen and stays 1 m out. Built: stacks ride along (headset rules), 7 camera angles, Wide camera (ultrawide lens + motion sensors, since Chrome's AR can't pick a lens), pen. Found and fixed: whiteboard drawings from the headset drew in the wrong place. ETA given: 35 min. AI: lens research, code, 29 new tests, release.

## 0.55.1 (2026-12-23)
- 19:16 (Brisbane), by voice: the fold-out solar panels had been replaced, not added to. Traced to v0.32, which removed the Dune 300W solar blanket along with the small camping batteries. Restored the original wireframe beside the newer arrays. ETA given: 25 min. AI: history search, restore, 1 new self-test, release.

## 0.56.0 (2026-12-29)
- 16:15 (Brisbane): one-person beds, cots and sleep systems, wireframes based on real product photos; mid-build she asked for only ones available in Brisbane (the European Disc-O-Bed was swapped for the model that ships from Capalaba). 15 objects in Furniture; raised beds are hollow so gear fits under them. ETA given: 35 min. AI: product, photo and stock research, scripted wireframes, 17 new self-tests, release.

## 0.57.0 (2027-01-01)
- 13:55 (Brisbane), by voice: Framespace running natively on the Steam Frame, same app, in passthrough. Built: a second export from the same code (SteamOS arm64, Vulkan Mobile renderer, alpha-blend passthrough), an on-headset installer that adds it to the Steam library, release pipeline. Checked in a simulated OpenXR headset (session starts; it offers no passthrough to test) and by comparing both renderers' pictures; not yet on a real Frame. ETA given: 40 min. AI: platform research, code, 3 new self-tests, release.

## 0.57.1 (2027-01-02)
- 14:43 (Brisbane): the Steam Frame version has to run without installing. Now one file you double-click; it finds the headset's SteamVR itself. The Steam library installer is optional. ETA given: 20 min. AI: research, code, start-up tests in a simulated headset, release.
