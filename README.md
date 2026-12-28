# OMW?

An addon for **World of Warcraft: Forever** that tells who is really on the way to the dungeon.

In Forever nobody teleports to a dungeon: everybody travels on their own. You form a group, they all say "omw", and you
cannot tell who is coming. OMW? will show, for each player of the group, what they are doing (on the way, flying,
stopped, at the door...) and how long they need, as an honest range and never as an invented exact time.

**It is being built, and there is nothing to install yet.**

## What it will and will not do

- It works even if the others do not have it.
- It needs no setup: it appears when the group forms and hides when you enter the dungeon.
- It never invites or whispers on its own.
- It speaks English and Spanish.

## Development

How to take part is in [CONTRIBUTING.md](CONTRIBUTING.md).

Once after cloning, install the tools and turn on the git hooks (needs Node.js, the version in `.nvmrc`):

```powershell
./tools/setup.ps1
```

Then every check runs with one command, and `npm run format` formats the code:

```powershell
npm run check
```

It runs the linter (luacheck), the formatter (StyLua), the checks of the texts, the TOC and the version, the tests of
the tools, and the tests of the addon, in Lua 5.1 and against a made-up game (`npm run test:core`). The hooks in
`.githooks` run the formatter and the linter on each commit, and every check on each push.

To load the working copy in the game, link it into its AddOns folder, and `/reload` after each change. `/omw` shows the
panel of the group, and `/console scriptErrors 1` shows the errors:

```powershell
./tools/link-wow.ps1                                   # the default WoW folder
./tools/link-wow.ps1 -WowRoot "D:\World of Warcraft"   # another one
./tools/link-wow.ps1 -Remove                           # remove the link
```

`/omw debug` turns on a log of what the addon sees and decides, off by default and without names, and `/omw log` shows
the end of it. `/omw probe` asks the game what no document says for sure: see
[WORKFLOW.md](docs/WORKFLOW.md#asking-the-game).

### Structure

`OMW.toc` lists every file in the order the game loads it.

```
Core/     namespace, modules, events of the game, localization, saved variables, what the game says of a player, one key
          for each of them, who is in the group, how they move, what they are doing and the debug log
Dev/      the probe, which asks the game what it answers. It is not packaged
Locales/  enUS (base) and esES (also used for esMX)
tests/    the tests of the addon, and the made-up game and interface they run against
UI/       the panel of the group, with the windows of the game
tools/    linking into the game, setup, and the checks of npm run check
tooling/  the guards behind the git hooks
docs/     how a change is made (WORKFLOW.md)
```

## License

GNU Lesser General Public License v3.0 (LGPL-3.0). See [LICENSE](LICENSE) for the LGPL terms and [COPYING](COPYING)
for the GNU GPL v3 they build on.
