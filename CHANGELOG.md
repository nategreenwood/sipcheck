# Changelog

All notable changes to SipCheck. Versions follow [semantic versioning](https://semver.org): MAJOR for breaking
changes, MINOR for new features, PATCH for fixes. When you release, the matching section below becomes the release
notes on GitHub and CurseForge.

## [Unreleased]

### Added
- Automated checks (CI) on every push: Lua syntax check, the fight simulations in `tests/` (including the one with
  Nate's Toolkit's nameplate code) and a test build.
- Automated releases: pushing a `v*` tag builds the zip, creates the GitHub release from this changelog and, once
  the CurseForge project is set up, uploads it to CurseForge (`curseforge/publish.ps1`).
- CurseForge listing and setup guide (`curseforge/listing.md`) and project logo (`curseforge/logo.png`).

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
