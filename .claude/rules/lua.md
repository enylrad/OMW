---
paths:
  - "**/*.lua"
  - "*.toc"
---

# Lua for the game

- **Lua 5.1, as the client runs it.** No `goto`, integer division or bit operators, and no `require`, `os`, `io` or
  `debug`. `time()` and `date()` are globals of the game.
- **One namespace.** Every file starts with `local _, ns = ...` and hangs what it shares from `ns`. A module is made
  with `ns:NewModule` and starts in `OnInitialize` and `OnLogin`. By then every file of the TOC has loaded, so nothing
  asks if a module exists. No new global: the ones that exist are listed in `.luacheckrc`, and a frame only gets a
  global name when the game needs one.
- **A new file goes into `OMW.toc` in the same commit**, after what it needs. `Core/Core.lua` loads first and `OMW.lua`
  last.
- **One game.** The addon is for WoW: Forever only, so nothing asks which game it is. Register events with
  `ns:RegisterEvent`, which skips the ones the client does not know.
- **Say how sure you are of an API.** Forever has its own: the source is the `forever` branch of
  [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/tree/forever), not a wiki about Retail. What it returns,
  whether it can be secret and whether it is protected is read there. What could not be checked is said, and what only
  the game can answer is asked with a probe before anything is built on it.
- **Look in [docs/KNOWLEDGE.md](../../docs/KNOWLEDGE.md) before asking the owner to try something.** It says what the
  game answered already, and how good the proof is. What is learned is noted there in the pull request that uses it,
  with its proof, and also what does not work.
- **What the game says about somebody is read in `Core/Client.lua`**, and nowhere else in the addon. It gives back a
  clean value or `nil`: the game answers `nil`, or a secret value that raises an error on any arithmetic, comparison,
  concatenation or use as a table key. A secret value is never handed to another function of the game.
- **`Dev/` is for the developer.** It is listed in the TOC between the marks of `do-not-package`, and nothing out of it
  needs it. It may read any API of the game, to learn what it answers.
- **`Core/` holds the logic and `UI/` shows it.** `Core/` creates no visible frame and does not call `UI/`: it sends a
  message with `ns:SendMessage`, and `UI/` listens. A message is always `ns.MESSAGES.<NAME>`, never its text, and a new
  one is added to that table (`Core/Core.lua`) with what goes along with it. Logic comes with its test.
- **What is saved outlives the version.** `OMWDB` is read by every later version: a change of its shape is a new entry
  in `MIGRATIONS` (`Core/Database.lua`), with a test that loads the old shape, and never a check in the module that
  reads it. A module saves in its own section, `ns.Database:Section(name, defaults)`, or `CharacterSection` for what is
  only of one character. Every list that grows has a named cap.
- **Nothing protected.** No change to a secure frame in combat (`InCombatLockdown`), no replacing a function of the game
  (`hooksecurefunc` only), nothing that plays for the player.
- **What another player sends is not trusted.** An addon message has a version, fits its size limit, and every field is
  checked for type and range before it is used.
- **Hot paths make no garbage.** Nothing that runs every frame or on every sample of the group creates a table or a
  closure.
- **What helps to know later why the addon said something** goes to `ns.Trace:Write`, which does nothing while the debug
  log is off. A word of an entry is added to `WORDS` (`Core/Trace.lua`), and any other text is not kept.
- **Numbers have a name**, at the top of the file, with a comment when the name cannot say why. A threshold says what it
  was measured with, or that it is a guess to be tuned.
- **The game is the proof before a release, and only the owner can give it.** Never say a change works in the game: say
  what to try there.

## What the addon never does

- It never calls `SendChatMessage`, `InviteUnit` or `C_LFGList.Search`, and calls `C_FriendList.SendWho` only inside a
  click of the player. Not even in a probe. `tests/promises.test.mjs` refuses these and the ones that do the same.
- It never writes to disk the name of another player, a GUID, or anything somebody typed. A log or a report keeps types,
  numbers, identifiers of the game and names of zones, and calls the players `P1`, `P2`...
