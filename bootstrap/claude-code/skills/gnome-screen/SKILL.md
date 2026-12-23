---
name: gnome-screen
description: GNOME desktop only (Ubuntu and other Linux with GNOME; not KDE, macOS, Windows or WSL). Takes a screenshot of this machine's screen and, to open a menu or a window for it, moves the mouse and presses keys. Use when asked for a print of the screen or of a menu, or to click something on the desktop. For a web page, use the browser tools.
---

# GNOME screen

One script, in this skill's folder, run with the system's Python (it has PyGObject; a venv, pyenv or conda Python does not):

```bash
/usr/bin/python3 -I <this skill's folder>/gnome_screen.py capture
/usr/bin/python3 -I <this skill's folder>/gnome_screen.py move 1618 16 click right wait 1 capture key esc
```

The second one opens the menu of a top bar icon, takes the screenshot and closes the menu. With no arguments it prints every step.

## Before you run it

- **A capture takes everything on the screen, and you read it.** Say so, ask the person to close what is sensitive (tokens, cloud consoles, conversations), and wait for the ok. `pick` lets them choose one area or window instead, within 60 s.
- **Mouse and keyboard act as the person.** Show the steps, get the ok, and ask them to leave the machine alone until it ends.
- **An approval or password window is the person's to answer**, your own permission prompt and GNOME's screenshot question included: stop and ask them.

## Permission

At the first `capture`, GNOME asks the person "Allow Applications to Take Screenshots?". `pick` never needs it.

- **Allow** is stored for every program of the user, with no expiry: until it is undone, any of them captures the whole screen without notice. Tell the person that before they answer. **When the work that needed the screenshots ends, undo it yourself, with no need to ask, and say you did**: the next work asks again.
- **Deny** is stored too: the next captures fail with `refused by the portal` and no question. With no answer in 25 s it fails the same way, and nothing is stored. Undo a Deny only if the person asks.

This undoes either answer:

```bash
gdbus call --session --dest org.freedesktop.impl.portal.PermissionStore --object-path /org/freedesktop/impl/portal/PermissionStore \
  --method org.freedesktop.impl.portal.PermissionStore.DeletePermission screenshot screenshot ''
```

Mouse and keyboard have no permission to store: GNOME lets any program of the user do it, and the orange indicator in the top bar is the only sign.

## Where to click

- `X Y` is a pixel of a whole-screen capture. The indicator pushes the icons next to it to the left, so find a top bar icon in a capture taken with the session open: `move <a point with nothing in it> capture`.
- An app's icon in Ubuntu's top bar opens its menu with the right button.
- Only monitors at 100% scale and not rotated: with another, `move`, `click` and `key` refuse.

## Files

`~/.cache/gnome-screen/shot-<date>.png`. The newest 100 stay, and it refuses with less than 5 GB free. Save a crop there too, with a name that starts with `shot-`, so it is cleaned with the rest. Copy out what the person wants to keep.
