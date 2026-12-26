# Changelog

## 1.7

### Added
- Nameplates: options for the countdown text, tooltips and spell categories. They existed in the profile but not in the menu.
- Nameplates: Mirror Images are also discarded by the red color of their health bar when class colors are enabled. The health check is still there.
- Nameplates: icons on NPCs. The option was in the menu but had no visible effect.
- Nameplates: players from other realms, shown as "Name (*)", and raid members 16 to 40.
- The swipe texture is loaded during the loading screen, not in the middle of a fight.

### Fixed
- Nameplates: icons flashed on Mirror Images every time the mage's auras changed.
- Nameplates: icons appeared on Mirror Images when an addon wrote the arena number on their plates.
- Nameplates: after disabling the module its icons stayed on screen, and the option could not be enabled again.
- Nameplates: tooltips could show a different aura from the one on the icon. The same happened on unit frames.
- Error when opening the nameplate options if no other addon provided the font list.
- Interrupts: Spell Lock rank 2 lasts 6 seconds, not 5.
- Interrupts: a channel is now recognized as interruptible also when the client returns `nil` instead of `false`.
- Error with Nether Protection rank 3, which pointed to a spell that doesn't exist.
- Error when CompactRaidFrame was loaded after BigDebuffs.
- Unit frames: party icons came back in raids.
- Unit frames: the name shown in test mode stayed on frames with a manual anchor.
- Raid frames: the *Enabled* option didn't stop all the changes.
- Raid frames: with several warning debuffs, the most important one in the list is shown.
- Raid frames: *Warning Debuffs* options now apply to every rank of the spell.
- Stoneform is recognized in every language.

### Changed
- Nameplates are found once and remembered, and settings are only applied when they change. This removes most of the work done ten times per second.
- Unit frames: an arena opponent's icon is updated as soon as the opponent appears or goes out of sight.
- The nameplate code is now in `Nameplates.lua`. The options are built by shared functions instead of repeated blocks.
- Removed code for spells and clients later than 3.3.5a, the global function `formatCooldownText` and two unused textures.
