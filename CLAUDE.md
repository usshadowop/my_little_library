# Notes for Claude sessions

<!-- Made from usshadowop/wow_addon_notes/templates/CLAUDE-TEMPLATE.md, trimmed to the standards the owner adopted
     for My Little Library. -->

My Little Library is a World of Warcraft: Forever addon that collects the books, notes, plaques and other lore you
read into a library you can reread, and shows on the world map what you have and have not found. The addon is the
`MyLittleLibrary/` folder; `MyLittleLibrary/docs/README.md` describes it, `MyLittleLibrary/tools/` holds the data
scripts (the game ignores both folders).

## First: read the shared notes, and work on the latest code

1. **Read `WOW-ADDON-QUICKSTART.md` in `usshadowop/wow_addon_notes`** before any addon work, and
   `research/ITEM-TEXT-AND-MAP-PINS.md` there before touching item text or the map pins. That repository is
   attached to this project; if it is not, ask the owner to add it in Project settings > Resources.
2. **Commit general findings back to `wow_addon_notes`** in the same chat that learned them, with a confidence tag
   ([doc] / [source] / [game] / [sim] / [unverified]) and the client build. What is true for any addon goes there;
   what is particular to My Little Library stays here. That repository's `CLAUDE.md` says how changes land.
3. Before you read code or build a zip: `git fetch origin main`, then fast-forward or rebase onto `origin/main`,
   and check that `git log -1 --oneline` and the `## Version:` in `MyLittleLibrary/MyLittleLibrary.toc` match the
   newest `main`. When you tell the owner what you looked at, name the version.
4. **Check the standards list.** `STANDARDS.md` in `wow_addon_notes` numbers every rule the owner has set. This
   repository has read it up to the marker below. If the list has newer entries, tell the owner what they are in
   one line each and ask which to adopt here; change nothing for them until the owner says so. Then move the
   marker (a documentation-only commit).

   **Notes read up to: S24 (2026-12-18).**

## Standards not adopted here

My Little Library is a specialised addon. On 2026-12-18 the owner chose to adopt only Escape-to-close (S21, already
in) and the scrolling settings window (S17, done in 1.1.1) from the standards it lacked. It does **not** take, unless
the owner asks later: a Pause switch (S13, S23), minimizing windows to the title bar and Minimize all (S11, S16),
saved and default window layouts (S14, S18), the Asleep rule (S20: its "Added to your library" chat lines are the
point of the addon), a `CHANGELOG.md` (S3) or a headless test suite (S4). Do not offer these again.

## Owner's standing rules

- **Ask before working on another addon.** When the owner asks about a different addon, ask first whether it is
  meant for this project before reading its code, attaching its repository or changing anything.
- **This game is World of Warcraft: Forever, not WoW Classic.** (Interface 16001.) Do not search for, read, cite or
  reason from Classic documentation, Classic forum posts, Classic addon guides or TradeSkillMaster's Classic data.
  Go by `wow_addon_notes`, this repo's code and docs, the `forever` branch of `Gethe/wow-ui-source`, Wowhead's
  Forever pages, and what the owner reports from the game.
- **Never use the whisper / "pst" sound (`SOUNDKIT.TELL_MESSAGE`).**
- **Options in two places:** the yellow gear cog (`media\Gear.tga`) next to the X on the library window opens the
  settings window, and the same settings have a page under Options > AddOns. The two match exactly (same options,
  order and sections, built by one function in `Options.lua`) and every option has a "?" help icon. Both scroll
  and the window is at most 85% of the screen tall (S17).
- **A minimap button with a "Show the minimap button" option**, on by default, in both options places.
- **Escape closes the addon:** every window is in `UISpecialFrames`.
- **Show the version in the settings window only**, read from the `.toc` with `C_AddOns.GetAddOnMetadata`.
- **This GitHub repository is the source of truth** (S8). Never edit the live folder and back-port.
- **Commit locally, push rarely (S24).** Every change is committed on this chat's `claude/...` branch as it is
  made, with its version raised and the lint run before each commit. Nothing is pushed to GitHub until the end of
  the session (the owner says the work is done, or the chat is wrapping up) or until the owner asks for a push (any
  message with "push" in it is the request). Each push costs free GitHub Actions minutes, so one push per session
  is the aim. When you do push, push the branch, fast-forward `main` (below), and give the owner the link
  `https://github.com/usshadowop/my_little_library/archive/refs/heads/main.zip`. Until then, tell the owner what is
  committed, what is deployed to the Drive folder, and what is waiting for a push. **The Drive folder does not
  wait for the push:** after every commit that changes the addon, copy `MyLittleLibrary/` from the local checkout
  into `G:\My Drive\Wow Add Ons\MyLittleLibrary` at once (replace the old one; skip `desktop.ini`), so the owner
  can /reload and test it. Only the order changed: commit, deploy, test, push later.
- **Ask before altering a feature that already exists (S22).** A change that only adds needs no word from the owner.
  A change that would break or alter what the addon already does (how a feature works, how it is opened, what a
  setting means, a default) is shown to the owner first, in a line or two per feature, and is not pushed until he
  says so.
- **Keep release zips out of the Drive folder.** Release and CurseForge zips live in the Claude project's files
  (`/mnt/project-files/curseforge/`).
- **Save tokens: hand routine work to cheaper models.** Mechanical sub-work (bulk fetching, scraping, data
  extraction, sweeps over many files, simple edits) goes to Haiku or Sonnet subagents with a narrow brief.
- **Line endings:** `.gitattributes` keeps bytes as they are; `Core.lua` uses CRLF, the other files LF. Keep them.

## Keep `main` in sync

Several chats may work on this repo, each on its own `claude/...` branch. `main` must always hold every finished
commit. The owner has approved fast-forwarding `main` this way.

While working: commit on your branch, run the lint, deploy to the Drive folder, do not push (S24).

When it is time to push (end of the session, or the owner asks): `git fetch origin main`; if `origin/main` moved,
`git rebase origin/main` and run the lint again; push your branch; then fast-forward `main`:
`git push origin HEAD:main`. Never force-push `main`. If the push to `main` is rejected, start again from the
fetch. Never end a session with commits that have not reached `main`: a commit only in the container is lost.

## Versions

Every commit that changes anything under `MyLittleLibrary/` raises `## Version:` in
`MyLittleLibrary/MyLittleLibrary.toc` (1.1 to 1.1.1 for a fix, 1.2 for a new feature) and starts its subject with
the addon name and version, e.g. `My Little Library 1.1.1: ...`. Commits that touch only documentation keep the
version.

## Checks

There is no headless test suite. Before each commit run the small Lua balance check on every changed file:
`python3 -I MyLittleLibrary/tools/luacheck_lite.py MyLittleLibrary/<File>.lua`. Say in your reply that it was not
tested in game.
