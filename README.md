This is a backport of the clock, alarm and stopwatch default addon that's available in the modern Classic client. This addon requires the ClassicAPI DLL mod to be loaded.

https://github.com/brues-code/ClassicAPI


Time appears on the minimap

<img width="173" height="164" alt="image" src="https://github.com/user-attachments/assets/4d973125-d5d2-48f5-a689-aa39c2d83923" />

Click time to open the alarm panel

<img width="370" height="487" alt="image" src="https://github.com/user-attachments/assets/4907ff50-cfc0-4fd1-bb1d-fd4beab62b0f" />

Stopwatch with pause / play / reset and close buttons

<img width="166" height="77" alt="image" src="https://github.com/user-attachments/assets/7b080c70-0351-44ce-a073-7e25780e192f" />


Known Issues: If you've changed your default font for a Chinese language friendly one, the alarm time dropdown boxes may extend beyond the boundary of the loot frame. This is a static texture so probably won't be fixed any time soon.

Notes: Dragonflight Reloaded / Dragonflight Reforged include their own code to fit the clock into their minimap; it uses ClassicClock's public functions, which this addon keeps unchanged.

## ClassicAPI edition (1.1.0)

This build runs only with the ClassicAPI DLL and uses the multi-TOC method:

- `ClassicClock_ClassicAPI.toc` is the real addon. ClassicAPI loads it in place of `ClassicClock.toc`.
- `ClassicClock.toc` is a stub for clients without the DLL. It prints one line at login and does nothing else, and it never touches your saved settings.
- `classicapi_check.lua` checks that the DLL provides every function the addon uses. If yours is too old, the addon names what is missing and disables itself.

### Usage

- **Left-click** the minimap clock to open the clock and alarm panel, and **right-click** it to open the options. When the alarm is going off, a click turns it off.
- `/alarm` opens and closes the clock panel.
- `/sw` or `/stopwatch` opens and closes the stopwatch. It also takes these arguments:
  - `/sw play`, `/sw pause`, `/sw reset` (`clear` and `stop` also reset)
  - `/sw 30` counts down 30 seconds, `/sw 5:00` five minutes, `/sw 1:30:00` an hour and a half
- **Options:** Game Menu > AddOn Options > Classic Clock has these settings:
  - show or hide the minimap clock
  - 24-hour clock
  - local time
  - date and daily reset in the tooltip
  - alarms on the Master channel
  - reset the stopwatch position
- **Key bindings:** Key Bindings > Classic Clock has Toggle Clock, Toggle Stopwatch, Play/Pause Stopwatch and Reset Stopwatch.

## Version history

**1.1.0 (ClassicAPI edition)**

- Gated to ClassicAPI with the multi-TOC method. The addon list shows "(Requires Classic API)".
- Fixed: the stopwatch position is now saved between sessions. The TOC declared a different variable from the one the code used.
- Fixed: the alarm now fires every day. Before, it fired only once per session.
- Fixed: the minimap clock tooltip now appears straight away on hover.
- Fixed: a change to AM/PM alone is now saved immediately.
- Fixed: the addon no longer replaces the stock `GameTime_GetTime()`, which other addons, such as DPSMate, call.
- New: `/sw` takes arguments, and countdowns work.
- New: tooltips on the stopwatch buttons.
- New: alarms play on the Master channel, so they're heard with sound effects muted. This can be turned off.
- New: the tooltip shows the realm date and the time until the daily reset (ClassicAPI `C_DateAndTime`).
- New: an AddOn Options page, and a setting to hide the minimap clock.
- New: key bindings.
- The zhCN/zhTW position offsets in `localization.lua` are now applied.
- The stopwatch tab fade now uses OnEnter/OnLeave instead of checking the mouse every frame.

**1.0** - the original Lua backport of the modern clock, alarm and stopwatch.
