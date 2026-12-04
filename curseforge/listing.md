# CurseForge setup and listing for SipCheck

Everything needed to put SipCheck on CurseForge. The release automation (`.github/workflows/release.yml` and
`curseforge/publish.ps1`) is already in the repo; it uploads to CurseForge on its own once steps 1–4 are done.

## One-time setup

1. **Create the project** at https://authors.curseforge.com/ → **Create Project**, using the values in
   [Project fields](#project-fields) below. Paste the [description](#description) with the editor set to
   **Markdown**, and upload `curseforge/logo.png` as the avatar.
2. **Optional dependency:** on the project's **Relations** tab add **Nate's Toolkit** (project 1851791) as an
   **Optional Dependency**. With it installed, SipCheck's advice shows under the target's nameplate. That support
   is in Nate's Toolkit's *Unreleased* changelog section, so it reaches CurseForge users with Nate's Toolkit's next
   release.
3. **Project ID:** copy it from the project page ("About Project") and add this line to `SipCheck/SipCheck.toc`
   (or give it to Claude to add):
   ```
   ## X-Curse-Project-ID: 123456
   ```
4. **API token for this repo.** GitHub secrets are per repository, so Nate's Toolkit's `CF_API_TOKEN` isn't visible
   here. Use the same CurseForge token (https://wow.curseforge.com/account/api-tokens, or make a new one) and add it
   yourself, so the token never passes through chat:
   ```powershell
   gh secret set CF_API_TOKEN --repo nategreenwood/sipcheck
   ```
   (it asks for the value), or GitHub → sipcheck → Settings → Secrets and variables → Actions → New repository
   secret, name `CF_API_TOKEN`.

Until steps 3 and 4 are done, a release still builds the zip and creates the GitHub release; the CurseForge step
says it was skipped.

## Releasing (every version)

1. Set `## Version: 1.2.0` in `SipCheck/SipCheck.toc` and rename `## [Unreleased]` in `CHANGELOG.md` to
   `## [1.2.0] - <date>` (with a fresh empty `## [Unreleased]` above it).
2. Commit and push.
3. `git tag v1.2.0` then `git push origin v1.2.0`.

The **Release** workflow checks the tag matches the TOC, runs the syntax check and the fight simulations, builds
`SipCheck-1.2.0.zip`, creates the GitHub release with that changelog section as its notes, and uploads the zip to
CurseForge tagged with the newest **WoW Forever** game version. A version with a dash (`1.2.0-beta.1`) becomes a
GitHub pre-release and a CurseForge **beta**.

By hand instead (from the repo root, with `CF_API_TOKEN` set for your Windows user):
```powershell
.\build.ps1
.\curseforge\publish.ps1                    # or -ReleaseType beta
.\curseforge\publish.ps1 -ListVersions      # check which game version Forever maps to
```

The first file needs CurseForge's moderation before it's public, usually within a day or two.

## Project fields

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Name | SipCheck |
| Summary | Learns how much mana each mob costs you to kill and tells you before the pull whether to drink first. Built for WoW Forever, where mana is hidden from addons during a fight. |
| Primary category | Quests & Leveling |
| Additional categories | Combat, HUDs, Class |
| Logo / avatar | `curseforge/logo.png` (512×512, made by `curseforge/make-logo.ps1`) |
| Source | https://github.com/nategreenwood/sipcheck |
| Issues | https://github.com/nategreenwood/sipcheck/issues |
| License | MIT License |
| Relations | Nate's Toolkit (1851791), Optional Dependency |
| Game version for files | WoW Forever (1.60.x) |
| Description | Everything below the line |

Screenshots help a listing a lot: once you've seen it in game, take a few (the box saying Drink, the line under a
nameplate with Nate's Toolkit, the options panel, `/sc status`) and add them on the project's **Images** tab.

---

![SipCheck](https://raw.githubusercontent.com/nategreenwood/sipcheck/master/curseforge/logo.png)

# SipCheck

**Drink now, or pull?** SipCheck learns how much mana *you* spend killing each kind of mob, and when you target the
next one it tells you whether you have enough, before you pull. Made for **WoW Forever**, for every class that
uses mana.

## What you see

Target a living enemy out of combat and SipCheck shows one of:

- **OK** (green): your mana covers this mob's usual cost plus your safety margin.
- **Drink** (red): you'll probably run dry. A sound plays once when you select it, and it turns green while you
  drink, as soon as you pass the mark.
- **Learning** (yellow): not enough kills of this mob (or similar mobs) yet to judge.

Each comes with the estimate, for example *~420 mana (8 kills)*, and *have 380, want 504*.

With **[Nate's Toolkit](https://github.com/nategreenwood/natestoolkit)** installed, the advice sits on one line
under your target's nameplate. Without it (or when the target has no nameplate on screen) it shows in SipCheck's own
small box beside the target frame, which you can move anywhere.

## How it learns

- **Mana per kill:** your mana just before the pull (including your opening cast) minus your mana the moment combat
  ends.
- **Per mob:** an average for each kind of mob. Recent kills count more, so it keeps up as you level and gear up.
- **Mobs you've never fought** get an estimate from similar ones: same creature type, rank (normal, elite, rare) and
  level compared with yours.
- **Several mobs in one fight:** the mana is split evenly between the mobs that died (or those fights can be skipped).
- **Not counted:** fights you run from, mobs that evade or survive, fights you die in, and mobs someone else tagged.
- Saved per character.

## Built for WoW Forever

Forever hides combat values such as your mana from addons during a fight, and blocks the combat log. SipCheck never
needs them: it reads your mana just before and just after each fight, and spots kills from the "You have slain"
messages and the mobs' death state. It tells you on your first fight whether your mana is hidden in combat on your
client (`/sc probe` checks any time).

## Commands

| Command | |
|---|---|
| `/sc` or `/sipcheck` | Options (also Esc → Options → AddOns → SipCheck) |
| `/sc status [name]` | Learned mobs with their average cost and kill count |
| `/sc margin 25` | Safety margin in % (default 20) |
| `/sc on` / `/sc off` | Turn SipCheck on or off |
| `/sc unlock` / `/sc lock` | Move the box |
| `/sc reset` | Forget what this character has learned |
| `/sc debug` | Explain any fight that wasn't learned |

## Options

Safety margin, how many kills before it advises, the Drink sound, a chat line for each learned kill, whether to
learn from multi-mob fights, and lock or reset the box's position.

## For addon authors

SipCheck shares its advice: `SipCheck.RegisterDisplay(owner, fn)`, `SipCheck.Refresh()` and `SipCheck.GetAdvice()`.
See the [README](https://github.com/nategreenwood/sipcheck#for-addon-authors).

## Feedback

Estimates way off, or a fight it should have learned from? Turn on `/sc debug`, then open an issue on
[GitHub](https://github.com/nategreenwood/sipcheck/issues) with what it printed and the output of `/sc status`.
