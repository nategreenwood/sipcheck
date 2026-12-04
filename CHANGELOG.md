# Changelog

## 1.0.0 - 2026-12-04

First version.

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
