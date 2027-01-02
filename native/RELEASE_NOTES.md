# Framespace 0.57.1: runs on Steam Frame without installing

Framespace for the Steam Frame is now **one file that you open and it runs**. No installer, no Developer Mode, no Steam library entry. **Not yet tested on a real Steam Frame.**

**Steam Frame**, on the headset's Desktop:
1. Download `framespace-steamframe.tar.gz` from this page in a web browser.
2. Right-click it (push the thumbstick in) > Extract > Extract here.
3. Open the folder and double-click **Framespace**.

To remove it, delete the folder. Your rooms are kept separately. Want it in your Steam library? That's what the optional `add-to-steam-library.py` is for.

**Quest 3:** nothing changes except the version number. Sideload `framespace.apk` as usual if you want it.

## Test on the Steam Frame
1. Double-click Framespace. Does it open around you, with the real room visible?

**Feedback I need:** yes or no. If no, the exact words on any message, and the newest file in `~/.local/share/godot/app_userdata/Framespace/logs`.

---

Everything from 0.57.0 is below.

## 0.57.0: now on Steam Frame too

The same app, now also built natively for SteamOS on the Steam Frame, with passthrough on from the start. **Not yet tested on a real Steam Frame.**

**Quest 3:** sideload `framespace.apk` over the version you have. Your rooms are kept, and nothing changes on the Quest.

**Steam Frame**, all on the headset:
replaced by the no-install steps in 0.57.1 above.

**Different on the Frame:** the room is black and white without the colour camera add-on, and there's no room scan, so real walls and tables don't snap by themselves. Trace walls with Wall draw and things stick to those.

## Test on the Steam Frame
1. Start it. Can you see the real room behind the tool chest?
2. Is the chest sitting on the floor, castors down?
3. Left Y-side buttons (D-pad) and right B: does the chest come over?
4. Grip a drawer handle and pull. Full grip (grip + trigger) a mini and carry it out.
5. Left View button: does the settings menu open?
6. Tape-measure something you know the length of.

**Feedback I need:** pass or fail for each, and the measured vs real length for 6. If it doesn't start, send `framespace.log` from `~/.local/state/framespace`.

---

Everything from 0.56.0 is below.

## 0.56.0: one-person beds, cots and sleep systems

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

**15 new objects in the Furniture drawer**, sized from product pages and shaped from product photos where I could open them. All sold in or shipping to Brisbane when checked on 29 Dec 2026.

- **Stretchers:** OZtrail Easy Fold (single, low rise, jumbo single), Coleman Instant Swagger, Wanderer spring mattress.
- **Cots:** Helinox Cot One Convertible (low, and on its high legs), Disc-O-Bed Large single.
- **Shelters you sleep in:** Darche Dusk to Dawn 1100 swag, OZtrail 1-person stretcher tent.
- **Guest beds:** Costway rollaway (open, and folded for storage), Giselle folding foam mattress.
- **Other:** Exped MegaMat LXW mat, Wanderer hammock on its stand.

Raised beds are open underneath, so you can store things under them. A mat dropped on a stretcher rests on the bed.

**Best guesses:** the stretcher tent's bed height (420 mm), the rollaway's height with its mattress on (380 mm), the high Helinox legs' shape and the hammock's sag. The Exped mat is drawn from its specs only.

## Test on the headset
1. Open the Power / Kitchen / Furniture drawer and take out the OZtrail Easy Fold stretcher single.
2. Slide a Rhino cargo case 600 underneath it.
3. Drop the Exped MegaMat LXW on top.

**Feedback I need:** does the case go under and stay on the floor, yes or no? Does any bed look wrong next to the real one, and if so, which?

---

Everything from 0.55.1 is below.

## 0.55.1

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

- **Dune 300W solar blanket is back in the Power drawer:** the fold-out panels, opened out at 45°. 0.32 removed them when the bigger solar arrays arrived. It's the same wireframe as before, and the newer arrays all stay. The 2.83 m length and 5-panel layout are still a best guess, not a confirmed spec.

## Test on the headset
1. Open the Power drawer and take out the Dune 300W solar blanket.

**Feedback I need:** is this the fold-out panel you remember, yes or no? If you own one, its unfolded length and width in mm.

---

Everything from 0.55.0 is below.

## 0.55.0

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

- **Everything back on the floor:** a saved Fix floor from an earlier session was lifting every object 30–50 cm. It's no longer reloaded at start: the headset's own floor is used. Fix floor (≡ menu) still works for the session if you need it.
- **1911 in the Tools drawer:** a wireframe replica with a working slide. Trigger fires: the slide blows back, there's a muzzle flash and flip, brass flies out to the right, and a spark lands where you're aiming. 7 + 1 rounds. When it's empty the slide locks back. **Stick click** drops the mag, a fresh one goes in, and the slide drops. Cursive *Customer Service Representative* is engraved down the left side of the slide. Just for fun: it doesn't touch your layout.

## Test on the headset
1. Start Framespace, drop a few objects and call the cart. Do they all sit on the floor?
2. Take the 1911 from the Tools drawer. Fire 8 shots, then stick click.

**Feedback I need:** floor right, yes or no (if not, how many cm and which way). For the 1911: does it sit right in the hand, is the engraving readable, and does the reload feel good?

---

Everything from 0.54.2 is below.

## 0.54.2

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

- **Workshop cart sits on the floor:** the tool chest now stands on the same floor as everything else, castors down. Before, after Fix floor (or Player move) it floated or sank by the floor shift. It now follows the floor when called over, slid, turned, loaded, and every frame.

## Test on the headset
1. Fix floor with a controller lying on the floor.
2. Y / B to call the cart, then grip the rails and slide it about.

**Feedback I need:** do the castors touch the floor? If not, too high or too low, and roughly how many cm.

---

Everything from 0.54.1 is below.

## 0.54.1

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

- **Undo / Redo split:** X (left hand) = Undo, A (right hand) = Redo. One tap each, no holding.
- **Gun delete is quicker:** a full trigger pull now deletes after 90 ms (was 100 ms).

## Test on the headset
1. Place something, tap X: gone. Tap A: back.
2. Gun on DELETE: full pull. Does it feel right now?

**Feedback I need:** pass or fail for each, and whether 90 ms is the sweet spot.

---

Everything from 0.54.0 is below.

## 0.54.0
**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

0.53a turned the menus into a tool chest. 0.54.0 makes the chest behave like real furniture.

- **Fixed: the chest faces you.** Its drawers were pointing away from you when it appeared and when Y / B called it over.
- **New: two hands turn the chest.** Grip the rails with both hands and walk it round. It moves and turns with your hands, like a real bench. One hand still slides it, and letting go with one hand doesn't make it jump.
- **New: mode strip on the back of the top.** Hands, Scale, Edit, Player move, Wall draw, Ceiling draw, Trace, Box (tip), Circle, Rect, Height, Angle, Path, Area, Volume and Drop now sit on a slanted strip along the back. Reach over and click, or point and click. Click the lit square again to go back to Hands. They're no longer in the Tools drawer.
- **Changed: smaller badge.** "F R A M E S P A C E   A R   W O R K S H O P" now has smaller, spaced-out lettering.
- **Changed: drawers open by hand only.** Clicking a handle no longer opens or closes a drawer. Grip the handle and pull it out or push it in.
- **Changed: full grip to take things out.** To take a tool or a mini, use grip and trigger together, like picking something up with your whole hand. Trigger alone does nothing there.
- **New: let go of a tool and it stays in the air.** Keep gripping to hold a tool, and use the trigger to work it. Let go of the grip and the tool floats right where you left it. Grab it again with a full grip. Letting go over the open Tools drawer puts it back.
- **New: as many pens as you like.** The pen never runs out in the drawer. Take one, set its colour, leave it in the air, then take another in a different colour.
- **New: RESET TOOLS** bar at the back of the Tools drawer. It sends every tool, floating or in a hand, back to the chest.
- **New object: Ineos Grenadier Station Wagon** (Vehicles drawer), at its real size, in green.
- **Buttons now:** grip = hold the tool. Stick click with a tool = that tool's extra action (tape: retract; cables: finish; square: back a step; gun: empty). Stick click with bare hands = back to Hands.

## Test on the headset
1. Press Y / B a few times from different spots. Do the drawers always face you?
2. Grip both end rails and swing the chest round. Does it turn with your hands, with no slipping?
3. Back strip: reach over and click Trace, then click it again. Can you read the squares, and are they easy to hit?
4. Try opening a drawer with a click (nothing should happen), then grip the handle and pull it.
5. Take the gun with the trigger alone (nothing should happen), then with a full grip.
6. Leave the tape, the gun and two pens of different colours floating around you. Pick one back up with a full grip.
7. Press RESET TOOLS. Is everything back in the drawer?
8. Vehicles drawer: is the Grenadier the right size, and is it green?

**Feedback I need:** pass or fail for each. For 3, tell me whether the strip is too far back to reach.
