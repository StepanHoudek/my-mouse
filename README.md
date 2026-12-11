# keyboard-mouse

Control the mouse from the keyboard on Windows. An [AutoHotkey v2](https://www.autohotkey.com/) script.

| Key | Action |
|---|---|
| **CapsLock** | Mouse mode on / off. While on, the pointer gets a blue outline. |
| `J` `K` `L` `;` | Move left / up / down / right. Speeds up while held; hold `A` for slow, precise moves. |
| `M` `,` `.` `/` | Scroll left / up / down / right. |
| `F` `D` `S` | Left / right / middle click. Hold `F` to drag. |
| Shift+CapsLock | Caps Lock on / off (the only way; it is kept off otherwise, so it can't turn on by accident). |
| Ctrl+Alt+F12 | Pause / resume the script. |

The keys are physical positions (scan codes), so they work on any layout, e.g. Czech QWERTZ.
Ctrl+M is let through even in mouse mode, for [Fluent Search](https://fluentsearch.net/) Screen Search.

## Setup
1. Install AutoHotkey v2: `winget install AutoHotkey.AutoHotkey --scope user`
2. Double-click `keyboard-mouse.ahk`.
3. To start it at login, put a shortcut to `keyboard-mouse.ahk` in the Startup folder (`Win+R` → `shell:startup`).

## Customise
- Speeds, scrolling and keys: the settings at the top of `keyboard-mouse.ahk`. Reload by double-clicking the file.
- Pointer outline: `pwsh -File make-cursor.ps1 -Color FFB000 -Width 4 -Alpha 230` rebuilds `keyboard-mouse.cur`.

## Limits
- Can't control windows running as administrator unless the script runs as administrator too.
  There, CapsLock acts as plain Caps Lock.
- In mouse mode the text cursor and link hand are shown as the outlined arrow.
