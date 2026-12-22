# Framespace Showcase

The Android phone companion to Framespace. The headset is for big layouts. The phone is for showing them, small changes, and catching real objects.

Version: [`VERSION`](VERSION), separate from the Quest app's. Current download: [latest release](https://github.com/FaradayMicrosystems/Framespace/releases/latest), file `framespace-showcase.apk`.

## Use it

| Do this | Get this |
|---|---|
| **Connect headset** | Link once. In the headset: left ≡ > Share to phone > Sharing on, then type its code |
| **Send this room** (in the headset) | It opens on your phone |
| **View in AR**, aim at the floor, tap | The room at true size. Move room: drag to slide, twist two fingers to turn |
| Tap an object, then drag it | Moves it and everything standing on it, including up onto a bench or shelf |
| **Whole room, Top, Front, Back, Left, Right, Inside** (3D view) | Camera angles |
| **Wide** (in AR) | The phone's widest camera, standing still. Drag to line up, pinch to resize. **Walk (AR)** goes back |
| **Pen** | Doodles hang 1 m out from the phone, where you drew them |
| **Add** | Any Framespace object, or one of your own (Custom) |
| **Box it** (in AR) | The dot locks to the floor. Tap each corner, tap the first one again, tilt up to the top edge, tap. Correct the sizes, name it, save |
| **Send** (in the 3D view) | Puts the room on the headset as a new room ending in "(phone)" |

If the headset sends a room you changed on the phone, your version is kept as "(phone edits)".

Wall and ceiling items keep their height on the phone. Snapping to walls and trailer hitches is headset only.

## How it works

- `web/` is the app. Chrome runs it, because Chrome does AR on Android phones.
- `server/Server.java` serves `web/` to Chrome on the phone itself and talks to the headset over Wi-Fi. It only listens on the phone.
- `android/` is the small app that starts both. It stops 20 minutes after you last used it, or from its notification.
- Chrome's AR can't choose a lens, so Wide closes AR, opens the camera itself and follows the motion sensors. The Android app tells it how wide each lens is.
- The headset side is `native/scripts/share.gd`. Port 47810, 6-digit code. Traffic isn't encrypted, so use Wi-Fi you trust.

The same app is at https://faradaymicrosystems.github.io/Framespace/showcase/ for anyone with a link. There it opens room files, but can't reach the headset.

## Build and test

```bash
sudo apt-get install -y aapt apksigner zipalign dalvik-exchange libandroid-23-java
showcase/build.sh                                       # build/framespace-showcase.apk
GODOT=path/to/godot node showcase/test/showcase.test.cjs   # phone app + real headset app together
```

To release: raise the number in `VERSION`, update `RELEASE_NOTES.md`, push to `main`.
