# BigDebuffs for WoW 3.3.5a

Shows crowd control, interrupts, immunities and other important auras as large icons on raid frames, unit frames and nameplates. Made for PvP and arenas.

![Icons with swipe and countdown on two enemy nameplates](docs/nameplates-arena.png)

This is a modified version of Tsoukie's BigDebuffs for 3.3.5a, with Schaka's nameplate support. It adds:

- A swipe animation and countdown on nameplate icons.
- Mirror Image detection, so the icon stays on the real mage.
- Settings for nameplates: position, size, font, spell categories, and separate anchors for enemies and friends.

![Nameplate icons with the time left on each aura](docs/nameplates-swipe.png)

*The numbers that replace the opponents' names come from another addon.*

## Requirements

- World of Warcraft 3.3.5a (build 12340).
- [ClassicAPI](https://gitlab.com/tsoukie-3.3.5/classicapi) by Tsoukie. Developed with version 1.34. Old versions such as 1.1.64 don't work.
- Optional: Tsoukie's CompactRaidFrame, for the icons on raid frames.

No modified client or DLL is needed.

## Installation

1. Download the code and extract it.
2. If the folder is called `BigDebuffs-main`, rename it to `BigDebuffs`.
3. Copy it to `Interface\AddOns`, next to `!!!ClassicAPI`.

## Settings

Type `/bd` or `/bigdebuffs` to open them. *Toggle Test Mode* shows sample icons while you adjust the position and size.

![Nameplate settings](docs/settings-nameplates.png)

Each spell can be hidden on unit frames or nameplates, or given its own priority:

![Settings of a spell](docs/settings-spells.png)

### Recommended game option

Enable **Class Colors in Nameplates** in *Interface > Combat*. It adds a second check to tell a mage from their Mirror Images.

## How nameplates work

The 3.3.5a client doesn't tell addons which unit a nameplate belongs to. BigDebuffs compares each plate with the units you have a token for: target, focus, arena opponents, party, raid, target of target and mouseover. An icon is shown when these match:

1. The name, or the arena number if another addon writes it on the plate.
2. The current and maximum health. With an arena number, only the maximum.
3. For enemy players, with class colors enabled: the health bar isn't pure red. Mirror Images keep the red color.

### Limits

- Enemies outside those units get no icon. In battlegrounds, that means your target, focus and mouseover.
- Two players with the same name and exactly the same health can't be told apart.
- On NPCs, if several plates have the same name and health, only your target's plate gets the icon.
- With *Show Tooltips* enabled, the icon blocks mouse clicks.

## Compatibility

- Works with the default nameplates.
- Addons that replace the default nameplates with their own may hide the pieces BigDebuffs needs.
- The icon on unit frames attaches to the Blizzard frames, ElvUI, Shadowed Unit Frames, Z-Perl, PitBull, NDui, bUnitFrames, sArena, GladiusEx and Cell.

## Credits

- **Jordon**: [BigDebuffs](https://github.com/jordonwow/bigdebuffs), the original addon.
- **Tsoukie**: [the 3.3.5a version](https://gitlab.com/tsoukie-3.3.5/bigdebuffs) this one is based on, and ClassicAPI.
- **Schaka**: [nameplate support](https://github.com/Schaka/WotLK-AddOns_TBC/tree/main/BigDebuffs).
