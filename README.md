# keyboard-mouse

Control the mouse from the keyboard on Windows. An [AutoHotkey v2](https://www.autohotkey.com/) script.

| Key | Action |
|---|---|
| **CapsLock** | Mouse mode on / off. While on, the pointer gets a blue outline. |
| **Ctrl+CapsLock** | Switch between right-hand and left-hand keys (remembered across restarts). |
| Shift+CapsLock | Caps Lock on / off (the only way; it is kept off otherwise, so it can't turn on by accident). |
| Ctrl+Alt+F12 | Pause / resume the script. |

In mouse mode:

| Action | Right hand | Left hand |
|---|---|---|
| Move left / up / down / right (speeds up while held) | `J` `K` `L` `;` | `A` `S` `D` `F` |
| Slow, precise moves (hold) | `A` | `;` |
| Scroll left / up / down / right (other hand than moving) | `Z` `X` `C` `V` | `M` `,` `.` `/` |
| Left click (hold to drag) / double-click / right click | `F` `D` `S` | `J` `K` `L` |
| Middle click: hold the double-click key (keep holding to drag) | `D` | `K` |

The keys are physical positions (scan codes), so they work on any layout; on Czech QWERTZ the right-hand mode's scroll keys read `Y X C V`.
When you stop moving, the pointer snaps onto a small button within reach (a tab's close `×`, a toolbar icon), unless it is already on something clickable. Hold the slow key while stopping to skip the snap; nudging away from a button you snapped to doesn't snap back to it.
Any other letter or digit leaves mouse mode and is typed as usual. If you started typing with mouse mode still on, the mouse keys you tapped at typing speed just before it are typed too, so "jak" stays "jak" instead of becoming "k". For that, a quick tap of a click key clicks 0.3 s after you let go, unless a letter comes first; holding it still drags, and tapping it twice still double-clicks at once.
Mouse mode also ends by itself after a left or double click lands in a text field.
With Ctrl held, keys go to the app as usual (Ctrl+C/V); the click keys give Ctrl+click.

## Setup
1. Install AutoHotkey v2: `winget install AutoHotkey.AutoHotkey --scope user`
2. Double-click `keyboard-mouse.ahk`.
3. To start it at login, put a shortcut to `keyboard-mouse.ahk` in the Startup folder (`Win+R` → `shell:startup`).

## Customise
- Speeds, scrolling and keys: the settings at the top of `keyboard-mouse.ahk`. Reload by double-clicking the file.
- Snapping: `SNAP_ON_STOP`, `SNAP_RADIUS`, `SNAP_MAX_SIZE`, `SNAP_DELAY_MS`.
- Leaving mouse mode: `TEXT_CLICK_EXIT`, `EXIT_AFTER_CLICK` (after every click); retyping: `RETYPE_GAP_MS` (0 = off), `RETYPE_TAP_MS`, `CLICK_WAIT_MS` (0 = click at once, but then words starting with a click key are lost).
- `SHORT_IS_DOUBLE := false` swaps the double-click key: short press = middle click, long press = double-click. `LONG_PRESS_MS` sets how long a long press is.
- Pointer outline: `pwsh -File make-cursor.ps1 -Color FFB000 -Width 4 -Alpha 230` rebuilds `keyboard-mouse.cur`.

## Limits
- Can't control windows running as administrator unless the script runs as administrator too.
  There, CapsLock acts as plain Caps Lock.
- In mouse mode the text cursor and link hand are shown as the outlined arrow.
- Snapping works only in apps that expose their buttons to UI Automation (browsers, Office, Explorer and most others; not games or some custom-drawn apps). Each snap takes about 0.1 s to look around.
- Leaving mouse mode on a click into a text field needs the app to show a text cursor or report the field to UI Automation.
