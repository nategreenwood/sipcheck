# SipCheck

A World of Warcraft addon for **WoW Forever** (client 1.60.1, Interface 16001). It learns how much mana you spend
killing each kind of mob, and when you target the next one it tells you whether you have enough mana or should
drink first.

```
 ┌──────────────────────┐
 │        Drink         │   red: not enough mana for this mob plus your margin
 │ ~420 mana (8 kills)  │   green "OK": go ahead
 │ have 380, want 504   │   yellow "Learning": too few kills to judge yet
 └──────────────────────┘
```

## How it works

- **Measuring a kill.** Your mana is read just before the fight (the last reading out of combat, or the reading
  taken when your opening cast began, so the opener counts) and again the moment combat ends. The difference is
  the cost of the fight. It's measured out of combat because WoW Forever hides your mana from addons during a
  fight (SipCheck checks this on your first fight and tells you; `/sc probe` shows it any time).
- **Which mobs were in the fight.** The mob you had targeted when combat started, plus any unit you can see
  (target, focus, mouseover, nameplates) that has you on its threat list or is targeting you.
- **Which mobs died.** A unit seen dead, the `You have slain X!` / `X dies.` combat messages, and the client's
  death events where it has them. The combat log is not used: it's blocked on Forever.
- **Not recorded:** fights where a mob is still alive at the end (you fled, it ran or evaded), fights you die
  in, and kills tagged by someone else. Turn on `/sc debug` to see why a fight was skipped.
- **Several kills in one fight:** the mana is split evenly between the mobs that died (4 at most). You can turn
  this off in the options; those fights are then not recorded at all. Splitting was chosen because pulls of two
  similar mobs are common, and skipping them would slow learning a lot; the rolling average smooths out the
  error when the two mobs weren't equally hard.
- **Averages.** Per mob, keyed on the NPC ID from its GUID. Each kill also feeds fallback averages by creature
  type + classification (normal, elite, rare) + level relative to yours, and by classification + level alone, so
  a mob you've never fought still gets an estimate from similar ones. The first kills are a plain mean; after
  that each new kill counts for 25% (an exponential moving average), so recent kills weigh more and the numbers
  follow you as you level and gear up.
- **Advice.** When you target a living mob you can attack, out of combat: OK if your mana ≥ expected cost ×
  (1 + margin); Drink otherwise; Learning while the mob (and similar mobs) have fewer kills than the minimum.
  If the cost plus margin is more than your whole mana bar and you're full, it says "OK (full)" in orange.
  Data is saved per character.

## Where the advice shows

- **With [Nate's Toolkit](https://github.com/nategreenwood/natestoolkit)** installed: one line under your target's
  nameplate, e.g. **Drink** ~420 mana (8 kills). Enemy nameplates must be on (V). If the target has no nameplate
  on screen, or you untick "SipCheck mana advice under your target" on Nate's Toolkit's Nameplates tab, SipCheck's
  own box shows instead.
- **Without it:** SipCheck's own box, beside the target frame until you move it (`/sc unlock`).

### For addon authors

```lua
-- fn(advice) runs whenever the advice may have changed. advice is nil when nothing should show, otherwise
-- { kind = "DRINK"|"OK"|"TIGHT"|"LEARNING"|"UNKNOWN", title = "Drink", text = "~420 mana (8 kills)",
--   detail = "have 380, want 504", r, g, b, estimate, kills, similar, learning, mana, maxMana, want, name, npc }.
-- Return true if you showed it (SipCheck hides its box), false to let SipCheck's box show it.
SipCheck.RegisterDisplay("MyAddon", fn)
SipCheck.Refresh()    -- ask for the advice again (say, your frame for the target just appeared)
SipCheck.GetAdvice()  -- the last advice handed out
```

Register at `PLAYER_LOGIN` (or when SipCheck's `ADDON_LOADED` fires), since either addon may load first.

## Commands

| Command | |
|---|---|
| `/sc` or `/sipcheck` | Options panel (also under Esc → Options → AddOns → SipCheck) |
| `/sc status [name]` | Learned mobs with average cost and kill count, plus the fallback averages |
| `/sc on` / `/sc off` | Turn SipCheck on or off |
| `/sc margin 25` | Safety margin in % (default 20) |
| `/sc unlock` / `/sc lock` | Drag the indicator somewhere else |
| `/sc reset` | Forget everything learned on this character (asks first) |
| `/sc probe` | Says whether your mana can be read right now |
| `/sc debug` | Chat line explaining each fight that wasn't learned |

## Install

```powershell
.\install.ps1
```

copies the `SipCheck` folder to `G:\Games\World of Warcraft\_forever_\Interface\AddOns\` (it finds WoW through
Battle.net, or pass `-WowPath`). Restart the game fully after installing a new addon; `/reload` isn't enough.

`.\build.ps1` makes `dist\SipCheck-<version>.zip`.

## Checks outside the game

```powershell
npm install --no-save luaparse@0.3.1 fengari@0.1.4
node tools/check-lua.js node_modules/luaparse SipCheck
node tests/run.js tests/harness.lua tests/scenarios.lua SipCheck
# with Nate's Toolkit checked out beside this repo:
node tests/run.js tests/harness.lua tests/ntk_scenarios.lua SipCheck ../natestoolkit/NatesToolkit
```

The first is a Lua 5.1 syntax check. The second runs fights against a mocked WoW API (with mana, names, GUIDs
and threat hidden in combat, and with them readable) and checks what gets learned and what the indicator says.
The mock is only as right as its guesses about the real client, so it doesn't replace testing in game.

## Releasing

Push a `v*` tag matching the TOC version (for example `v1.2.0`) and GitHub Actions builds the zip, creates the GitHub
release from `CHANGELOG.md` and uploads it to CurseForge. Every push also runs the checks above. The one-time
CurseForge setup, the release steps and the listing text are in [curseforge/listing.md](curseforge/listing.md).

## Known limits

- If Forever hides mob names and GUIDs in combat, an add you never land the killing blow on (a pet kill, say)
  can't be told apart from other players' kills nearby, so its mana is counted against the mob you pulled. An
  add that runs off alive in that case isn't noticed either.
- Mana you regain during the fight (potions, Evocation, regen ticks) lowers the measured cost. That's usually
  what you want to know (net mana), but a fight where you used a potion will look cheap.
- Characters without mana (warriors, rogues) get nothing; druids are measured on their mana bar.

## In-game test checklist

1. Fully restart WoW, then check SipCheck is ticked in the AddOns list. `/sc` opens the options panel.
2. `/sc probe` out of combat: "your mana is readable: N".
3. Target a mob you've never fought: the indicator appears beside the target frame saying **Learning** /
   "no kills yet". Enter combat: it hides. Target a friendly NPC or a corpse: it hides.
4. Kill a mob solo. On your first fight a chat line says whether mana is hidden in combat. After the kill:
   "<Mob>: N mana. Average ~N (1 kill)". Check N against your mana bar before and after.
5. Kill two more of the same mob: the indicator now says **OK** or **Drink** with "~N mana (3 kills)".
6. Spend mana until it says **Drink** (a sound plays once when you target it), then drink: it turns **OK**
   while you're still drinking, once you pass the "want" number.
7. Target a different mob of the same type and level: it shows an estimate from "similar mobs".
8. `/sc debug`, then pull a mob and run away until combat drops: "fight not learned: ... still alive".
9. Pull two mobs and kill both: two chat lines with "(split 2 ways)". In the options untick "Learn from
   fights with several kills" and repeat: "fight not learned: 2 mobs killed".
10. With Nate's Toolkit installed (the build with SipCheck support) and nameplates on (V): the advice shows under your target's
    plate and SipCheck's box is hidden. Untick "SipCheck mana advice under your target" on NTK's Nameplates tab:
    the box comes back. Target a mob whose plate is off screen: the box shows.
11. `/sc unlock`, drag the indicator, `/sc lock`, `/reload`: it stays where you put it.
12. `/sc margin 50` and `/sc status`: the margin shows 50% and your learned mobs are listed.
13. `/sc reset`, accept: `/sc status` says no mobs learned.

## License

MIT, see [LICENSE](LICENSE).
