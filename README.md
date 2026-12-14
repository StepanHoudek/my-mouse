# keyboard-mouse

Control the mouse from the keyboard on Windows. An [AutoHotkey v2](https://www.autohotkey.com/) script.

| Key | Action |
|---|---|
| **CapsLock** | Mouse mode on / off. While on, a blue dot shows in the bottom-right corner of the main screen and the pointer gets a blue outline. |
| **Ctrl+CapsLock** | Switch between right-hand and left-hand keys (remembered across restarts). |
| Shift+CapsLock | Caps Lock on / off (the only way; it is kept off otherwise, so it can't turn on by accident). |
| Ctrl+Alt+F12 | Pause / resume the script. |

In mouse mode:

| Action | Right hand | Left hand |
|---|---|---|
| Move left / up / down / right (speeds up while held) | `J` `K` `L` `;` | `A` `S` `D` `F` |
| Slow, precise moves (hold; slows down gradually, `MOVE_DECEL`) | `A` | `;` |
| Scroll left / up / down / right (other hand than moving) | `Z` `X` `C` `V` | `M` `,` `.` `/` |
| Left click (hold to drag) / double-click / right click | `F` `D` `S` | `J` `K` `L` |
| Middle click: hold the double-click key (keep holding to drag) | `D` | `K` |

The keys are physical positions (scan codes), so they work on any layout; on Czech QWERTZ the right-hand mode's scroll keys read `Y X C V`.
When you stop moving, the pointer snaps onto a small button within reach (a tab's close `×`, a toolbar icon), unless it is already on something clickable. Hold the slow key while stopping to skip the snap; nudging away from a button you snapped to doesn't snap back to it.
Any other letter, digit or `/` leaves mouse mode and is typed as usual (`/` only in right-hand mode; in left-hand mode it scrolls right). If you started typing with mouse mode still on, the mouse keys you tapped at typing speed just before it are typed too, so "jak" stays "jak" instead of becoming "k". A left click among them still clicks (so the text may land where the pointer is); a double or right click stops the retyping, since typing after it would replace a word or pick a menu item.
Mouse mode also ends by itself after a left or double click lands in a text field. Leaving mouse mode that way or with CapsLock forgets the keys pressed before it, so nothing is retyped; if you start typing before that click has ended the mode, the keys up to the click are dropped and only the ones after it are retyped.
With Ctrl held, keys go to the app as usual (Ctrl+C/V); the click keys give Ctrl+click.
A left-button drag copies what it selected, with the mouse or in mouse mode: when you let go, the script sends Ctrl+C. Plain clicks don't, so copy → click → paste still works. Terminals are skipped (Ctrl+C would stop the running program; they copy on select themselves). Any drag counts, so moving a window or dragging files also copies whatever is selected in that app.

## Setup
1. Install AutoHotkey v2: `winget install AutoHotkey.AutoHotkey --scope user`
2. Double-click `keyboard-mouse.ahk`.
3. To start it at login, put a shortcut to `keyboard-mouse.ahk` in the Startup folder (`Win+R` → `shell:startup`).

## Customise
- Speeds, scrolling and keys: the settings at the top of `keyboard-mouse.ahk`. Reload by double-clicking the file.
- Snapping: `SNAP_ON_STOP`, `SNAP_RADIUS`, `SNAP_MAX_SIZE`, `SNAP_DELAY_MS`.
- Copy after a drag: `AUTO_COPY`, `AUTO_COPY_DRAG`; terminals skipped: the `noAutoCopy` group next to them.
- Mouse mode dot: `DOT_SIZE` (0 = none), `DOT_COLOR`, `DOT_CORNER` (`TL`, `TR`, `BL`, `BR`), `DOT_MARGIN`.
- Leaving mouse mode: `TEXT_CLICK_EXIT`, `EXIT_AFTER_CLICK` (after every click); retyping: `RETYPE_GAP_MS` (0 = off), `RETYPE_TAP_MS`.
- `SHORT_IS_DOUBLE := false` swaps the double-click key: short press = middle click, long press = double-click. `LONG_PRESS_MS` sets how long a long press is.
- Pointer outline: `pwsh -File make-cursor.ps1 -Color FFB000 -Width 4 -Alpha 230` rebuilds `keyboard-mouse.cur`.

## Limits
- Can't control windows running as administrator unless the script runs as administrator too.
  There, CapsLock acts as plain Caps Lock.
- In mouse mode the text cursor and link hand are shown as the outlined arrow.
- Snapping works only in apps that expose their buttons to UI Automation (browsers, Office, Explorer and most others; not games or some custom-drawn apps). Each snap takes about 0.1 s to look around.
- Leaving mouse mode on a click into a text field needs the app to show a text cursor or report the field to UI Automation.
