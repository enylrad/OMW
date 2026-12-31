# Workflow

How a change goes from an idea to `develop`, so that the last one is as good as the first. What holds in any repository
of the owner is in [git.md](../.claude/rules/general/git.md); this is what is particular here.

## The cycle of a change

1. **Decide.** A fix or a tool change needs nothing first. Something a player will see differently is shown to the owner
   before it is coded, as a drawing with every state in it. Something that depends on what the game answers waits until
   the owner has asked the game, with a probe.
2. **Build**, on a branch from `develop`: the logic in `Core/` with its test, then what is saved, then what `UI/` shows.
   A fixed fault starts with the test that shows it. While working, run only the tests of what changes.
3. **Self-check.** `npm run check`, and the whole diff read again as if somebody else had written it.
4. **Try it in the game.** Only the owner can: say what to try, and with how many players. What it teaches of the game is
   noted in [KNOWLEDGE.md](KNOWLEDGE.md). See below.
5. **Open the pull request**, with the documents updated in it, once no other is open.
6. **Correct** with new commits. **The owner approves and merges, always.**

## Checks

| Moment | What is checked |
| --- | --- |
| Claude runs a command | It does not skip the hooks, rewrite pushed history, push to the main branches, approve or merge |
| `git commit` | The branch, the message, and that the staged Lua is formatted and passes the linter |
| `git push` | The branch, that nothing is left uncommitted, and `npm run check` |
| Pull request (`.github/workflows/ci.yml`) | The title and the messages, `npm run check` on a clean machine, and that the addon packages |

`npm run check` runs, in order: the linter (luacheck), the formatter (StyLua), the texts, the TOC, the version, the
tests of the tools and the tests of the addon. Each one says the file and what is wrong. `npm run format` formats the
code.

`./tools/setup.ps1` prepares a clone once: the hooks, the tools of npm and the linter.

**GitHub runs the same checks on every pull request**, and the rules of `.github/rulesets/` let nothing be merged into
`develop` or `master` without them. The `OMW` artifact of a run is the addon as it would be published.

## Trying it in the game

Nothing here can run the game, so no check replaces this.

- `./tools/link-wow.ps1 -WowRoot "<World of Warcraft folder>"` links the clone into WoW: Forever. The game then loads
  **the branch that is checked out**: do not switch branches while trying one.
- `/reload` loads a change. If a file that is new in the TOC does not load, restart the game. `/console scriptErrors 1`
  shows the errors of Lua.
- Most of the addon only shows in a group, with somebody who travels. Say what each player has to do, and prefer what
  the owner can try alone when it proves the same.
- The game writes the saved variables on `/reload` and on logout, and not before. Each character also has a file of
  their own, with where they go and their flight masters. It is emptied when a character is created with the name of a
  deleted one.

## Asking the game

What the game answered already is in [KNOWLEDGE.md](KNOWLEDGE.md), with how good the proof is: look there first. What no
document says for sure is asked to the game with the probe, `Dev/Probe.lua`. It is a tool of the developer: the packager
leaves it out, and it speaks only English.

The answer is noted in KNOWLEDGE.md in the pull request that uses it: the proof, how it was tried and what it does not
cover. What the roadmap had to ask goes out of it then.

| Command | What it asks |
| --- | --- |
| `/omwparty probe env` | The client, and what it hides from addons where the player is |
| `/omwparty probe self` | Where the character is, how fast it goes, its hearthstone |
| `/omwparty probe taxi` | The flight masters. With the flight map open, also which ones can be reached |
| `/omwparty probe entrances` | The entrances of dungeons that the game shows on its maps |
| `/omwparty probe all` | The four above |
| `/omwparty probe party` | Everything the game says of each one in the group |
| `/omwparty probe raid` | The same in a raid, with a watch and the messages, for a minute. Somebody else in it has to type it too, at the same time |
| `/omwparty probe comms` | If the addons of a group can talk to each other. Somebody else in it has to type it too, in the same minute |
| `/omwparty probe lfg` | What the finder shows right now: the zone, the level and the class of who is listed. Search first, with its button |
| `/omwparty probe finder` | If the finder still works, buttons and all, while the addon writes in its rows and under its help. It stays until a `/reload` |
| `/omwparty probe whisper` | For ten minutes, what is known of who whispers, and what the `/who` that the player types says of them |
| `/omwparty probe watch [seconds]` | Looks at the group every second, 60 if no number is given, and saves what changes |
| `/omwparty probe facing` | Where the player looks, on each frame for 90 seconds, and whether it is the way they go. An arrow points to where the command was typed |
| `/omwparty probe mark <activity> [door]` | Saves where the player stands as the door of a dungeon |
| `/omwparty probe status [activity]` | What the addon believes that each one is doing and how long they need, and every change until `status off` |

A word after the command is its label, such as `/omwparty probe env inside`. The line in the chat says how many answers
came and how many were secret or missing. The whole report is in `OMWDB.dev`, in
`_forever_\WTF\Account\<account>\SavedVariables\OMW.lua`, after a `/reload`. It holds no name of a player. The last 40
reports are kept, and every mark.

The group goes to the dungeon of its listing, or else to the one that you look for in the finder. With a number,
`/omwparty probe status 802` chooses another one, as the list of the panel does. What it says is only in the chat, with
the names.

## The images

An image is not more than twice as big as it is drawn. One that is drawn at several sizes, or that takes more than
64 KB, goes in the format of the game: its `TGA` is in `tools/art/`, which is not packaged, and `npm run art` writes the
`BLP` to `Media/`. A test refuses a `BLP` that is not the one of its `TGA`. The game only sees a new file after it is
opened again.

## The travel data

`Data/World.lua` is generated, and never edited by hand. `npm run build:data` writes it from the tables of the client
that wago.tools publishes, for the build named in `tools/data/tables.mjs`. The tables are downloaded once into a folder
that Git ignores.

What the tables do not say is in `tools/data/manual.json`, with where it comes from: which zone and faction each dock is
of, the tram and the portals, where one zone joins another, and which zone each dungeon is in. A boat or a zeppelin is
there only if its route is, and a door marked in the game (`/omwparty probe mark`) replaces the one of the client.

The dungeons that are new in Forever have no door in the tables. Some have a rough one in `manual.json` (`isRough`): the
point of the map that several guides agree on. It is good to know how far the dungeon is, and never says that somebody
is at the door. The addon learns the door of a dungeon when the player walks into it, and saves it in `OMWDB.entrances`,
by the map of the dungeon. No command is needed: the game writes the file when the character logs out. From there, the
door can be brought to `manual.json` for everybody, in the place of the rough one.

### The ground

`Data/Ground.lua` is how much longer than a straight line the way on foot is, from each square of 200 yards of a land to
each of its places and doors, and in which squares somebody can be. It is generated too. What it was measured with is
not in the repository: it reads the ground, the buildings and the water of an installed client, without changing
anything of it, looks for the shortest way over squares of two yards, and leaves only the ratios here. The ground itself
is of Blizzard, and is never published. The lifts, the harbor gate of Stormwind and the tunnel of Talondeep Path were
joined by hand.

A place that moves more than 60 yards, or a new one, has no measure and goes in a straight line, made longer by what is
usual. After adding passes or doors, it has to be measured again.

### When the game changes

When the game changes its flights, change the build there and run it again. `tests/world_data_test.lua` compares the
result with flights that were timed in the game: add the ones that you time.

## The debug log

`Core/Trace.lua` tells why the addon said what it said, after a real group. It ships with the addon, off by default.

| Command | What it does |
| --- | --- |
| `/omwparty debug` | Turns the log on or off. It stays that way after a `/reload` |
| `/omwparty log` | Tells what the addon takes of the processor and of the memory, and shows the last entries |
| `/omwparty log clear` | Forgets them all |

The last 5,000 entries are in `OMWDB.debug`, in the same file as the reports of the probe, after a `/reload`. Each one
is a line: the moment, in epoch seconds, what happened, who (`ME`, `P1`, `P2`... or `-` for nobody) and its values. The
numbers of the players start again on each login. It holds where the player goes by, every ten seconds while they move,
and never where somebody else is. What is quoted from a log anywhere is read first, to be sure that nobody can be known
by it.

### What the addon takes

With the log on, `Core/Cost.lua` writes a `COST` every five minutes: the share of the processor in percent, the
milliseconds of the worst frame, and the frames where the addon took more than 5 and more than 50 milliseconds. The game
measures it since it was opened, loading included, and it is the same share that its list of addons tells. The memory is
only in `/omwparty log`, because to know it the game counts the one of every addon.

### How often a range is right

With the log on, `Core/Estimate.lua` writes a `RANGE` each time that what is told of a member changes. After playing,
`/reload` or log out, and compare it with when each one arrived:

```powershell
npm run journeys -- "<World of Warcraft>\<game>\WTF\Account\<account>\SavedVariables\OMW.lua"
```

- It says which share of the time the range was right, by level, by how they went and by how long it took. The goal is 9
  out of 10, with who arrived too early and too late in the same measure.
- A journey counts from the first thing that was told, or from the last rest of five minutes, until the door or
  the meeting stone. Who left, or was there already, does not count.
- The values of a `RANGE` are the soonest and the latest as told, in minutes, the same in seconds before they are rounded,
  the number of the dungeon, the level, the number of the class, the zone and `MODEL`.
- **Whoever changes how the time is calculated or rounded adds one to `MODEL`**, in `Core/Estimate.lua`. The script
  counts only the newest one, so that two ways are never mixed.
- Some 30 journeys of a kind are needed to know its share to within ten points.

## Pull requests

- **`develop` only takes squash merges**, and the title of the pull request is the commit that stays. **`master` only
  takes the merge commit of a release**: see [RELEASING.md](RELEASING.md).
- **One at a time**: `gh pr list --state open` says if there is another, and a non-empty list means stop.
- **About 400 lines written by hand.** Translations of texts already counted, generated files (the travel data) and a
  formatting pass do not count.
- **Never `gh pr create --fill`**: the description is the template, filled in. It is a draft while it isn't ready.
- **What is published under the owner's name has no em dashes.**

## Commits

- **Types:** `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci`, `chore`, `revert`.
- **Scope**, optional: a module or an area, such as `status`, `estimate` or `release`.
- **Summary:** in lower case, imperative ("add", not "added"), no final period, 72 characters at most with the type and
  the scope.
- **Body**, optional: what changed and why, in plain technical prose. No attribution lines.

```
feat(status): tell who waits for the boat from who is stopped
fix(roster): keep the state of a member who reconnects
chore(release): 1.0.0
```

## Documents

| Document | When it changes |
| --- | --- |
| `CLAUDE.md` and `.claude/rules` | A rule was missing, or is not needed any more |
| `README.md` | What the addon does, or how to work on it, changes |
| `CHANGELOG.md` | In the pull request of each release: see [RELEASING.md](RELEASING.md) |
| `CONTRIBUTING.md` | How to take part changes |
| `docs/WORKFLOW.md` | Something in the process failed |
| `docs/RELEASING.md` | How to publish changes |
| `docs/CURSEFORGE.md` | What a player can do changes. It is the description of the addon on CurseForge, in both languages |

`.claude/rules/general/` names nothing of this repository, so it can be copied as it is to any other of the owner. A new
rule goes there only if it would be true with another language and another product.
