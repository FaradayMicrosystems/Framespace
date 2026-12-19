# Framespace 0.46 (Quest 3)

**Install:** sideload `framespace.apk` over the version you have. Your rooms are kept.

Five fixes from your list.

1. **Structures have floors.** The storage shed, gazebos, carport and both site shelters now have a real floor. Things dropped inside land on the structure's floor, even when it's up on a deck or a trailer.
2. **The floor moves with the room.** In Player move, when you shift or lift the room, its floor goes with it. Things you drop land on the room's floor, not the real one under your feet. Real tables and walls from Space Setup are ignored until you press Tools > Reset position.
3. **Pin / Unpin picks the right thing.** X / A acts on what your pointer actually touches first. Standing inside a shed or container, it no longer always grabs the structure. Pointing at nothing inside one still gets the structure.
4. **Player move sticks swapped.**
   - Left stick: forward / back walks you, left / right turns you.
   - Right stick: up / down raises or lowers you, left / right slides you sideways.
5. **Tools menu (stick click):**
   - **Box draw** is now in it.
   - **Hold and let go to pick:** hold the stick click, point at a tool with the same hand, let go. That tool is picked and the menu closes. Let go over nothing and it just closes. A quick click still leaves the menu open, as before.
   - Tools menu only. **X / A no longer picks on release:** hold or tap, it stays open and you pull the trigger to pick. Y / B is unchanged (trigger to pick).

Everything from v0.45 is still in.

## Test on the headset
1. Put a storage shed down, walk in, drop a pallet inside. Does it land on the shed floor?
2. Player move: lift yourself about 1 m with the right stick, then drop a box. Does it land on the room's floor (which went down with the room), not the real floor?
3. Inside the shed, point at a pallet and press X / A. Does the menu say the pallet's name? Pin it, then unpin it. Then point at the shed wall: does it say the shed?
4. Player move: left stick forward and back, then left and right (turn). Right stick up and down, then left and right (slide). Do they feel natural?
5. Hold stick click, point at Box draw, let go. Is Box draw picked and the menu closed? Quick-click stick: does the menu stay open?
6. Hold X, point at Duplicate, let go: nothing should happen. Pull the trigger on it: does it duplicate?

**Feedback I need:** pass or fail for each step, and for any fail, what you saw instead.
