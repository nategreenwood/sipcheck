# Changelog

All notable changes to SipCheck. Versions follow [semantic versioning](https://semver.org): MAJOR for breaking
changes, MINOR for new features, PATCH for fixes. When you release, the matching section below becomes the release
notes on GitHub and CurseForge.

## [Unreleased]

## [2.0.0] - 2026-12-05

### Changed
- **SipCheck works on WoW Forever now.** Forever hides your current mana from addons all the time, not only in
  combat, so 1.x could never learn anything there. SipCheck no longer reads your mana:
  - It learns the cost of a kill by adding up the mana cost of every spell you cast in the fight, plus the
    ones cast in the 6 seconds before the pull (your opener, a totem).
  - To say Drink or OK, it works out what share of your max mana the target needs and hands that threshold
    to the game. The game compares it with your hidden mana and shows the right word, so it still turns OK
    while you drink.
- The box's second line reads "need 504 of 1100" instead of "have 380, want 504", since your current mana
  isn't known to SipCheck.
- `/sc probe` and `/sc status` say what your client lets SipCheck read and how Drink / OK is decided.
- API 2 for other addons: advice of kind `CHECK` means the game decides. Show both words and call
  `SipCheck.ApplyVerdict(advice, drinkRegion, okRegion)`. Nate's Toolkit needs 2.3.1 or later for the
  nameplate line.

### Removed
- The Drink sound: playing it would mean SipCheck comparing your hidden mana itself.
- The "is mana hidden in combat" check on your first fight.

## [1.2.0] - 2026-12-04

First release on CurseForge.

### Added
- SipCheck is on CurseForge, with a project logo. Each release is built and uploaded automatically from GitHub,
  with its notes taken from this changelog.
- Automated checks on every change: a Lua syntax check, the fight simulations in `tests/` (including the one with
  Nate's Toolkit's nameplate code) and a test build.

### Changed
- The icon in the AddOns list is now a conjured water (`INV_Drink_20`) instead of a wineskin.

## [1.1.0] - 2026-12-04

### Added
- With [Nate's Toolkit](https://github.com/nategreenwood/natestoolkit) installed, the advice shows under your
  target's nameplate instead of in SipCheck's box. When the target has no nameplate on screen, or that option is off
  in Nate's Toolkit (Nameplates tab), the box shows as before. The options panel says which is in use.
- Public API for other addons: `SipCheck.RegisterDisplay(owner, fn)`, `SipCheck.Refresh()`,
  `SipCheck.GetAdvice()`.

### Fixed
- The Drink sound now plays once when you select the target, however the displays refresh.

## [1.0.0] - 2026-12-04

First version.

### Added
- Learns the mana each kill costs you: your mana just before the pull minus your mana right after combat ends.
- Keeps a per-mob average keyed on the NPC ID, plus fallbacks by creature type, classification and level
  relative to yours, so mobs you have never fought still get an estimate.
- Rolling average: a plain mean for the first kills, then each new kill counts for 25%.
- Fights with several kills are split evenly between the dead mobs (option to skip them instead). Fights where
  a mob survives, you die, or someone else tagged the mob are not recorded.
- Indicator next to the target frame: Drink, OK or Learning, with the estimate and kill count. Movable, with an
  optional sound when a target shows Drink.
- `/sc` options panel (on/off, safety margin, kills before advising, sound, chat reports, multi-mob fights,
  lock, reset), `/sc status`, `/sc probe`, `/sc debug`.
- Data is saved per character (`SipCheckDB`).
