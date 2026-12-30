# OMW?

OMW? is an addon for World of Warcraft: Forever, where nobody teleports to a dungeon. It tells the leader of a group
who is really on the way, what each one is doing and how long they need. It never invents precision, never invites or
whispers on its own, needs no setup, and is useful even if nobody else has it.

This file is about OMW?. The rules that hold in any repository of the owner (working together, code, git) are in
`.claude/rules/general/`. Claude Code loads both; with another assistant, read them.

## Where things are

Read what the task needs, not everything.

| To | Read |
| --- | --- |
| Write Lua, or know what the addon never does | [.claude/rules/lua.md](.claude/rules/lua.md) |
| Write or translate a text or the release notes | [.claude/rules/texts.md](.claude/rules/texts.md) |
| Write a test, or know what is checked where | [.claude/rules/tests.md](.claude/rules/tests.md) |
| Know what loads, and in which order | [OMW.toc](OMW.toc) |
| Follow the process, run the checks, try a change in the game, open a pull request | [docs/WORKFLOW.md](docs/WORKFLOW.md) |
| Know what the game answered already, before asking the owner to try it, or note what was learned | [docs/KNOWLEDGE.md](docs/KNOWLEDGE.md) |
| Know what is still to be done, or note something for later | [docs/ROADMAP.md](docs/ROADMAP.md) |
| Publish a version, or handle a secret | [docs/RELEASING.md](docs/RELEASING.md) |

Claude Code loads `lua.md` and `texts.md` on its own when a task touches Lua, a text or the changelog.

## What is particular here

- Branches start from `develop`: `feature/<name>`, `fix/<topic>`, `docs/<topic>`, `build/<topic>`, `test/<topic>` or
  `release/<version>`. `master` holds released versions only.
- Pull requests into `develop` are always squashed; releases reach `master` with a merge commit.
- The first version published was 1.0.0-beta.1. The 0.x versions are only notes in the changelog, without a tag.
- The repository is private: the hooks are the check, and the CI runs only for a version or by hand. The rulesets of
  `.github/rulesets/` are for a public one. Players never see it, so nothing for them links to it.
- **The game runs nowhere but in the game.** The tests run `Core/` against a made-up API. `npm run check` is every
  check there is. After that the owner tries the change, and the game loads the checked-out branch through the link of
  `tools/link-wow.ps1`: `/reload`, with `/console scriptErrors 1`. Say what to try. Never say a change was verified in
  the game.
- **Much of what the addon needs from the game is not documented for sure**, such as the position of the others. It is
  asked to the game first, with a probe the owner runs, and the owner decides with the answer. Then it is noted in
  `docs/KNOWLEDGE.md`, so that nothing is asked twice.
- **Nothing of another addon enters the repository**, neither code nor data, unless its license allows it here (LGPL-3)
  and is kept beside it. GPL and "All Rights Reserved" do not. Another addon may be looked at to know what exists.
- **There are no previews.** Where the general rules ask for a preview of a screen, here the owner looks at it in the
  game. Screenshots are welcome when the interface changes, with made-up names, and no pull request waits for them.
- The product speaks English, Spanish (the one of Spain), French, German, Portuguese (the one of Brazil) and Italian.
  The release notes and the page of CurseForge are only in English and Spanish.
- `gh` acts as the account of the owner, in the same call: `GH_TOKEN=$(gh auth token -u enylrad) gh …` in Git Bash, or
  `$env:GH_TOKEN = gh auth token -u enylrad; gh …` in PowerShell.
