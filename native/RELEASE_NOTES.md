# Framespace 0.54.2 (Quest 3): bug fix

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
