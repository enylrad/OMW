# Writing tests

**A test is useful if it fails when the behavior breaks.** Coverage only says that the code ran.

Nothing here can run the game. A test loads the Lua of the addon outside it, with the API of the game replaced by
made-up answers. No coverage figure is asked for: no tool measures it without a native Lua.

`npm run test:core` runs every `tests/*_test.lua` in Lua 5.1, each test in a new one. A file starts with
`local suite = ...` and gets from it `test`, `equal`, `load` (the addon, before any event), `login` (with the saved
variables given) and `game`, which is `tests/game.lua`: the client and its events. When `Core/` starts using another API
of the game, its answer is added there as the client gives it, read in the `forever` branch of `Gethe/wow-ui-source` or
seen with a probe. An error inside a module or a handler does not stop the addon, but it fails the test, unless the test
expects it and takes it with `game.takeErrors()`.

`UI/` is loaded only when a test asks for it with `suite.useInterface()`, which gives the made-up interface of
`tests/widgets.lua`: what a player can read, click and drag. It draws nothing, so it never says how anything looks. A
method of a widget that is not there is an error: it is added after reading in the source of the client that it exists.

`tests/messages.test.mjs` runs with them and only reads the code: every message it names is in `ns.MESSAGES`, and every
message there is used.

`tests/promises.test.mjs` also runs with them, and only reads the code: it refuses the functions of the game that
invite, write to somebody or search. A name is taken out of its list only when the owner decided that the player may do
that with a click, and then only for the file that has it.

| What | How it is checked |
| --- | --- |
| Logic in `Core/` | A test, through the interface of its module |
| What is saved | A test that loads data as an earlier version saved it |
| Messages from other players | A test with malformed, oversized and hostile input |
| What is written to disk about the others | A test that looks for their names in it |
| What `UI/` says, and what the player does with it | A test, through what is on the screen |
| How the game answers, and how `UI/` looks | In the game, by the owner |
| Texts, the TOC and the version | `npm run check` |

- Test what a player or another module would notice, not how it is done inside: rewriting the code without changing what
  it does breaks no test.
- Write the expected value by hand. Calculating it with the same code proves nothing.
- Include what is awkward: nothing yet, a value the game gives as nil or as a secret, the same event twice, events out
  of order, somebody who leaves in the middle.
- Replace only what is outside: the API of the game and the clock.
- The players of a test have made-up names, with a surname, as in the game.
- A fixed fault in `Core/` starts with the test that shows it.
- Moving logic to `UI/` to avoid a test, or a test that checks nothing, is cheating.
