# Changelog

All notable changes to SipCheck. Versions follow [semantic versioning](https://semver.org): MAJOR for breaking
changes, MINOR for new features, PATCH for fixes. When you release, the matching section below becomes the release
notes on GitHub and CurseForge.

## [Unreleased]

## [2.5.0] - 2026-12-10

### Added
- **Look** section in the options: how the advice reads, in SipCheck's box and wherever Nate's Toolkit shows it
  (under your target's nameplate, in its tooltips). *Drink / OK as* an **icon** (a water bottle when you should
  drink, a green tick when you're fine, a yellow ? while learning; the default), a **word**, or **none**.
  **Details** adds the cost after it, in your own words: `{cost}`, `{source}`, `{need}`, `{max}`, `{percent}`
  and `{name}` are filled in (`~{cost} mana ({source})` by default). Off by default; with *None* they always show.
- A text you set in Nate's Toolkit 2.5 to 2.7 moves here the first time Nate's Toolkit 2.8 runs.
- For addon authors: API 3. `SipCheck.GetLook()`, `SipCheck.FormatAdvice(advice)`, `SipCheck.IconFor(advice)`,
  `SipCheck.ICONS` and `SipCheck.AdoptLook(t)`.

### Changed
- The box shows just the icon by default. Turn on *Details* in the Look section for the cost and the
  "need 504 of 1100" line.

## [2.4.0] - 2026-12-05

### Added
- For addon authors: `SipCheck.GetAdviceFor(unit)` works the advice out for any unit (the mouseover, a nameplate,
  a party member's target) the same way as for your target, for tooltips. It returns nil in combat and for units
  that aren't living mobs you can attack, and hands nothing to the registered displays. `SipCheck.API` is still 2:
  check that the function exists before calling it.

### Changed
- Tests: Nate's Toolkit 2.5's choice of where the advice shows (under the plate, own box, hidden) and its
  customisable text on the nameplate and tooltip.

## [2.3.0] - 2026-12-05

### Added
- **First-sight guesses.** A mob you've never fought, with no similar mobs learned yet, now gets Drink or OK
  straight away. The guess comes from every kill so far, scaled by the mob's level compared with yours (about 10%
  per level) and its rank (rare x1.6, elite x2.5), and adjusted for its creature type once you've killed a few of
  that type. It reads "~339 mana (guess)" and gets 25 points of extra safety margin. After a mob's first kill,
  its own cost is blended in ("1 kill + guess"), and from the minimum kills on its own average takes over.
  Bosses and ?? mobs get no guess. `/sc status` shows the baseline. For addon authors, the advice has a `guess`
  field.

### Fixed
- A totem or ward that died in the fight (a Razormane Seer's Healing Ward) counted as a second kill, so the mana
  was split and the mob you fought looked half as costly. Totems and wards are left out now, and any learned
  before are dropped when you log in.

## [2.2.0] - 2026-12-05

### Fixed
- Fights weren't learned when you cast a spell the game has no cost data for (a weapon proc, an item or an
  internal spell): SipCheck took it for a hidden cost and skipped the whole fight, so mobs stayed on Learning.
  Those spells now count as free.

### Added
- SipCheck keeps the last 20 fights and what became of them (learned, or why not) in its saved data, so a fight
  that wasn't learned can be looked into afterwards.

## [2.1.0] - 2026-12-05

### Added
- Options panel: a **Where it shows** section that says where the advice is going right now (SipCheck's box, or
  under your target's nameplate with Nate's Toolkit), with a button to Nate's Toolkit's options when it's installed.
- `/sc move` moves the box; run it again (or `/sc lock`) when done. In the options, **Move box** / **Done moving**.
- For addon authors: `SipCheck.RegisterDisplay(owner, fn, info)` takes an optional `info` table (`where`, `shows`,
  `options`) so SipCheck's panel can say where the advice goes and link to your settings, and
  `SipCheck.OpenOptions()` opens SipCheck's panel. `SipCheck.API` is still 2; 2.0 calls work unchanged.

### Changed
- The options panel is laid out in sections (Advice, Where it shows, Learning, Learned data) with even spacing,
  shorter hints and the version beside the title.
- The box is a flat dark panel with a thin grey edge; the words carry the colour, so the edge no longer changes
  with the advice. Its lines are centred and it sizes itself to its text.
- Plainer wording: "box" everywhere instead of "indicator"; "costs about a full bar: drink to full" for mobs that
  need more than a full bar; no "kill one to start" line under "no kills yet"; the learned-kill chat line reads
  "Kobold Miner: 300 mana (2 casts). Now ~310 over 3 kills."
- `/sc status` includes what your client lets SipCheck read (what `/sc probe` printed), and calls the fallback
  averages "similar mobs". `/sc probe` and `/sc unlock` still work but are no longer in the help.

### Removed
- The "Lock indicator position" checkbox: **Move box** / **Done moving** does the same. Saved positions and the
  saved lock setting are kept.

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
