# SipCheck

A World of Warcraft addon for **WoW Forever** (client 1.60.1, Interface 16001). It learns how much mana you spend
killing each kind of mob, and when you target the next one it tells you whether you have enough mana or should
drink first.

By default it's one icon: a **water bottle** when you should drink, a **green tick** when you're fine, a
**yellow ?** while it's still learning a mob. Turn on **Details** (options, Look) for the numbers too:

```
 ┌──────────────────────┐
 │      [bottle]        │   water bottle: not enough mana for this mob plus your margin
 │ ~420 mana (8 kills)  │   green tick: go ahead
 │   need 504 of 1100   │   yellow ?: too few kills to judge yet
 └──────────────────────┘
```

## How it works

- **Measuring a kill.** WoW Forever hides your current mana from addons at all times (only your max mana is
  readable), so SipCheck never reads it. Instead it adds up the mana cost of every spell you cast in the fight,
  plus the ones cast in the 6 seconds before combat started (your opener, a totem). Costs come from the game's
  spell data and are read after the fight if the client hides them during it. Mana you regenerate during the
  fight isn't subtracted: the question is how much mana to start the fight with.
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
- **First sight.** For a mob with no kills of its own and no similar mobs yet, SipCheck guesses. Every kill is
  turned into what a normal mob of your level would have cost: about 10% less for each level the mob was above
  you, and divided by 1.6 for a rare or 2.5 for an elite. Those make one overall average, plus one per creature
  type, which counts as much as the overall average after 3 kills of that type. A new mob's guess multiplies its
  level and rank back in. Mob health is hidden from addons on WoW Forever, so level and rank are what there is to
  go on. Guesses start once you have a few kills of anything (the same minimum as the advice), and they say
  "(guess)". A guess gets 25 points of extra margin (45% with the default 20%), so it leans towards Drink.
  After a mob's first kills its own cost is blended in ("1 kill + guess") and the extra margin shrinks. From the
  minimum number of kills, the mob's own average takes over. Bosses and ?? mobs get no guess.
- **Totems and wards** (a Razormane Seer's Healing Ward) that die in a fight aren't kills: all the mana goes to
  the mob you came for. They're recognised by creature type, or by name when the type is hidden.
- **Advice.** When you target a living mob you can attack, out of combat: OK if your mana ≥ expected cost ×
  (1 + margin, plus the extra margin on a guess); Drink otherwise; Learning while there is too little to go on
  (no kills of the mob or similar mobs, and too few kills overall for a guess).
  SipCheck can't make that comparison itself, because your mana is hidden from it. It works out what share of
  your max mana the mob needs and gives the game a step curve at that share. The game evaluates the curve
  against your hidden mana (`UnitPowerPercent`), and the result only goes to the words' visibility: "Drink"
  shows below the share, "OK" from it up. It updates as your mana changes, so it flips to OK while you drink.
  A mob that costs more than about a full bar shows OK only when you're full. Data is saved per character.

## Where the advice shows

- **With [Nate's Toolkit](https://github.com/nategreenwood/natestoolkit)** installed: one centred line under your
  target's nameplate (Nate's Toolkit 2.3.1 or later), and on mobs' tooltips. Enemy nameplates must be on (V). If
  the target has no nameplate on screen, or you pick *Own box* on Nate's Toolkit's Nameplates tab, SipCheck's own
  box shows instead.
- **Without it:** SipCheck's own box, beside the target frame until you move it (`/sc move`, or **Move box** in
  the options).

Each setting lives in one place. SipCheck's options hold everything about SipCheck: on or off, the safety margin,
how many kills before it advises, how the advice reads (Look: icon, word or none, and the details), what it learns
from, and its box. Nate's Toolkit 2.8 and later follow the Look; Nate's Toolkit keeps only where its own frames
show the advice, and how big. Each panel has a button to the other:
**Nate's Toolkit options** in SipCheck's, **SipCheck options** in Nate's Toolkit's Nameplates tab. SipCheck's panel
also says where the advice is going right now.

### For addon authors

```lua
-- fn(advice) runs whenever the advice may have changed, including every mana tick out of combat. advice is nil
-- when nothing should show, otherwise { kind, title, text = "~420 mana (8 kills)", detail = "need 504 of 1100",
--   r, g, b, estimate, kills, similar, guess, learning, want, maxMana, threshold, tight, name, npc }.
-- guess is true when the estimate is worked out from other mobs (first sight, or a mob's first kills blended
-- with that); the text then says "(guess)" or "(1 kill + guess)".
-- kind "CHECK" (WoW Forever): the game decides. Put two words, "Drink" and "OK", in the same spot (colours in
--   SipCheck.COLORS) and call SipCheck.ApplyVerdict(advice, drinkRegion, okRegion): it sets their alpha from the
--   game's comparison with your hidden mana. Never read those alphas back; they are secret.
-- kind "DRINK" / "OK" / "TIGHT" (clients where mana is readable), "LEARNING", "COST": title says it.
-- API 3: show it the way the user set it in SipCheck's options (Look):
--   SipCheck.GetLook() -> { look = "icon" | "word" | "none", details = true | false, format = "~{cost} mana ..." }
--   icon: SipCheck.ICONS.DRINK / .OK in the same spot with ApplyVerdict on them for "CHECK", else
--   SipCheck.IconFor(advice) (nil for COST). details (and always with "none"): SipCheck.FormatAdvice(advice).
-- Return true if you showed it (SipCheck hides its box), false to let SipCheck's box show it.
SipCheck.RegisterDisplay("MyAddon", fn, {   -- the third argument is optional (new after 2.0.0)
    where = "under your target's nameplate", -- SipCheck's options panel says where the advice goes
    shows = function() return myDb.showSipCheck end, -- false while your user has your display turned off
    options = function() OpenMyOptions() end,        -- SipCheck's panel shows a "MyAddon options" button
})
SipCheck.Refresh()     -- ask for the advice again (say, your frame for the target just appeared)
SipCheck.GetAdvice()   -- the last advice handed out
SipCheck.GetAdviceFor("mouseover") -- the same table for any unit, worked out on the spot (for tooltips); nil in
                                   -- combat or when it isn't a living mob you can attack. New after 2.2.0: check
                                   -- type(SipCheck.GetAdviceFor) == "function" first
SipCheck.OpenOptions() -- open SipCheck's options panel (to link to it from yours)
```

`SipCheck.API` is 3 (2.x was 2, without the Look; 1.x was 1: its advice always carried the verdict in `title`).
`SipCheck.AdoptLook({ look, details, format })` takes look settings your addon kept before, once, and only while
the user hasn't set the Look in SipCheck's options.

Register at `PLAYER_LOGIN` (or when SipCheck's `ADDON_LOADED` fires), since either addon may load first.

## Commands

| Command | |
|---|---|
| `/sc` or `/sipcheck` | Options panel (also under Esc → Options → AddOns → SipCheck) |
| `/sc on` / `/sc off` | Turn SipCheck on or off (the **Enabled** box in the options) |
| `/sc status [name]` | Learned mobs with average cost and kill count, the similar-mob averages, and what this client lets SipCheck read (current mana, max mana) and how Drink / OK is decided |
| `/sc margin 25` | Safety margin in % (default 20) |
| `/sc move` | Drag the box somewhere else; `/sc move` again or `/sc lock` when done |
| `/sc reset` | Forget everything learned on this character (asks first) |
| `/sc debug` | Chat line explaining each fight that wasn't learned |

`/sc unlock` and `/sc probe` (the client line of `/sc status` on its own) still work.

## Options

Esc → Options → AddOns → SipCheck, or `/sc`:

- **Advice:** Enabled, Safety margin, Kills before advice.
- **Look:** Drink / OK as Icon, Word or None; **Details** (the cost after it) and its text, with `{cost}`,
  `{source}`, `{need}`, `{max}`, `{percent}` and `{name}` filled in; **Defaults**. Nate's Toolkit follows it too.
- **Where it shows:** where the advice is going now, **Move box** / **Done moving**, **Reset position**, and a
  button to Nate's Toolkit's options when it is installed.
- **Learning:** a chat line for each learned kill; whether to learn from fights with several kills.
- **Learned data:** list it in chat, or forget everything (asks first).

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

The first is a Lua 5.1 syntax check. The second runs fights against a mocked WoW API (current mana always hidden
as on Forever; names, GUIDs, threat and spell costs hidden in combat, and readable) and checks what gets learned
and what the box says. The mock's secret values raise an error on any comparison or arithmetic.
The mock is only as right as its guesses about the real client, so it doesn't replace testing in game.

## Releasing

Push a `v*` tag matching the TOC version (for example `v1.2.0`) and GitHub Actions builds the zip, creates the GitHub
release from `CHANGELOG.md` and uploads it to CurseForge. Every push also runs the checks above. The one-time
CurseForge setup, the release steps and the listing text are in [curseforge/listing.md](curseforge/listing.md).

## Known limits

- If Forever hides mob names and GUIDs in combat, an add you never land the killing blow on (a pet kill, say)
  can't be told apart from other players' kills nearby, so its mana is counted against the mob you pulled. An
  add that runs off alive in that case isn't noticed either.
- Mana you regain during the fight (regen, potions, Evocation) isn't counted, and neither are costs a proc
  waived (a free cast from Clearcasting still counts at full price). Both make the estimate a little high, which
  errs on the side of drinking.
- Mana spent without casting a spell (an item's on-use effect, say) isn't seen.
- A first-sight guess knows only the mob's level, rank and creature type. Two mobs alike in those can differ a
  lot (a caster that heals itself, a mob that runs away), which is why a guess gets the extra margin.
- The Drink sound from 1.x is gone: deciding to play it would mean comparing your hidden mana in Lua.
- Characters without mana (warriors, rogues) get nothing; druids are measured on their mana bar.

## In-game test checklist

1. Fully restart WoW, then check SipCheck is ticked in the AddOns list. `/sc` opens the options panel: four
   sections (Advice, Where it shows, Learning, Learned data), nothing overlapping or cut off, the version beside
   the title.
2. `/sc status` out of combat; its second line: "Out of combat: current mana hidden, max mana readable (N).
   Drink / OK: shown by the game".
3. Target a mob you've never fought: the box appears beside the target frame saying **Learning** /
   "no kills yet". Enter combat: it hides. Target a friendly NPC or a corpse: it hides. The box is a flat dark
   panel with a thin grey edge, its lines centred, sized to its text.
4. Kill a mob solo. After the kill: "<Mob>: N mana (K casts). Now ~N over 1 kill." Check N against the costs
   of the spells you cast (spell tooltips).
5. Kill two more of the same mob: the box now says **OK** or **Drink** with "~N mana (3 kills)".
6. Spend mana until it says **Drink**, then drink: it turns **OK** while you're still drinking, once your bar
   passes the "need N of M" mark. Only one of the two words is ever visible.
7. Target a different mob of the same type and level: it shows an estimate from "similar mobs".
8. `/sc debug`, then pull a mob and run away until combat drops: "fight not learned: ... still alive".
9. Pull two mobs and kill both: two chat lines with ", split 2 ways". In the options untick "Learn from
   fights with several kills" and repeat: "fight not learned: 2 mobs killed".
10. With Nate's Toolkit installed and nameplates on (V): the advice shows under your target's plate, the whole
    line (Drink / OK and the cost) centred under the plate, and SipCheck's box is hidden. SipCheck's options say
    "Under your target's nameplate (Nate's Toolkit)", and **Nate's Toolkit options** opens its Nameplates tab.
    There, untick "Show SipCheck's advice under your target": the box comes back, and SipCheck's options now say
    its own box. **SipCheck options** on that tab opens SipCheck's panel. Target a mob whose plate is off
    screen: the box shows.
11. **Move box** in the options (or `/sc move`), drag the box, **Done moving** (or `/sc lock`), `/reload`: it
    stays where you put it. **Reset position** puts it back beside the target frame.
12. `/sc margin 50` and `/sc status`: the margin shows 50% and your learned mobs are listed.
13. `/sc reset`, accept: `/sc status` says no mobs learned.
14. After a few kills of anything, target a mob of a type or level you haven't killed yet: it shows **Drink** or
    **OK** with "~N mana (guess)", and `/sc status` shows the first-sight baseline.
15. Kill a Razormane Seer together with its Healing Ward: one chat line for the Seer, not "split 2 ways".

## License

MIT, see [LICENSE](LICENSE).
