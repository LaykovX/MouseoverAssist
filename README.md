# Mouseover Assist (WotLK 3.3.5)

Mouseover / help / harm / modifier macros with their own keybinds. `/moa` opens the window.

- **Macros**: Help (friendly mouseover), Harm (hostile mouseover) and Modifier (Alt / Ctrl / Shift) sections. Each spell can be picked from a spellbook list, dropped from the spellbook, typed (name or spell ID) or shift-clicked from the spellbook while its box has focus.
- **Keybind**: own binding (override binding, separate from the game's). Per zone it can be Off / Normal / Priority.
- **Activation**: zones where the addon works (outside, BG, arena, 5 man normal / heroic, 10 / 25 man normal / heroic, old raids).
- **Press down**: buttons are registered `AnyDown`, and SnowfallKeyPress (if installed) converts the bindings by itself.
- **Class Profile**: account-wide, per class; export / import (`MOA1:` strings).
- Macros are saved per character (`MouseoverAssistCharDB`).

Generated macro example:
`/cast [mod:alt,@player]Renew; [@mouseover,help,nodead]Renew; [@target,help,nodead]Renew; [@mouseover,harm,nodead][@target,harm,nodead]Holy Fire`

Not tested in game: check errors with `/console scriptErrors 1`.

## Install
Copy the **`MouseoverAssist`** folder (the one inside the downloaded zip, next to this README) to `World of Warcraft\Interface\AddOns\`, or download `MouseoverAssist.zip` from [Releases](../../releases/latest) and extract it into `AddOns`.
