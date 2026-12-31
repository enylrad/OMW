# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

The order is the one of the versions. The first to be published are the betas of 1.0.0: see
[RELEASING.md](RELEASING.md). Whatever changes how something looks or moves needs a prototype that the owner approves
before it is coded.

## Before 1.0.0

### Languages

- **Somebody who speaks them has to review French, German, Portuguese and Italian.** They were written with the words of
  the client, and nobody has read them in the game.
- **Russian**, if somebody can review it. Korean and Chinese are for later.

### How long each one needs

The owner decided on 2026-12-29 to tell a **likely range**, such as "10-20 min", which can be wrong now and then: the aim
is one time out of ten. It is told since then, and only one player was timed. Each step is a pull request, or a few:

1. **Tune the likely range** with the journeys of somebody of a low level, who goes around the monsters.
2. **The long flights of the player**, by the flight masters that they know. Their latest is up to 108 seconds short.
3. **What each addon knows of its player**, told to the group: their speed, flight masters, teleports with their
   reagents and Legacy.
4. **A warlock who can summon** at the door, or beside the player, with two more. Needs a prototype.
5. **The speed that is seen** of who does not have the addon. With a likely range it changes little, and it can take the
   travel form of a druid for a mount, so it goes last and only if the record of the journeys asks for it.

How often a range is right is measured with `npm run journeys`, as
[WORKFLOW.md](WORKFLOW.md#how-often-a-range-is-right) tells. Only a druid of level 40 has played with that record on. What
it needs most is somebody of a low level, somebody with a mount and somebody of level 60.

### The world

- **Dungeons without a door:** Karazhan Crypts, Demon Fall Canyon and the service entrance of Stratholme.
- **Doors that are only known roughly**, so nobody is told to be at them: Maraudon, Dire Maul, The Drowned City,
  Blackmaw Hold, Alcaz Prison, Excavation Site: Wetlands, Ruins of Lordaeron, The Shaper's Terrace and Krol'dok
  Stronghold. Walking in through one with the addon makes it exact.
- **The meeting stones of the other dungeons.** Only six are known, and at any other one who waits there has not arrived.
  Each one is marked standing beside it.
- **Where the towns of Zephras Isle and Powderfuse Port are.** The client does not say it, so a hearthstone that goes
  there counts for nothing.
- **The passes to the new zones** were never crossed with the addon: Redridge, the Badlands and the Swamp of Sorrows to
  Riverglades, Winterspring to Mount Hyjal, and Desolace to Shen'dralas. Whoever goes there with the debug log on
  settles it. The ground also has a gentle way from the Burning Steppes to Riverglades that no guide tells of.

### Publishing

- **Pictures of the game** in the gallery of CurseForge, with the names of the players covered.

## For the second beta

The owner decided on 2026-12-30 that it waits for these two. In this order:

### The arrow to the dungeon

The addon already looks for the shortest way, so it can say the next step of it. The owner approved
[its prototype](https://claude.ai/artifact/VWz16ndqjsn217zeLqYrWc), which only the owner can open, on 2026-12-30:

- Its picture is the arrow of amber that the owner chose, "Tosca", in three dimensions: copies of it one over another,
  lying in front of the player. The owner chose how much on 2026-12-30, after seeing it in the game.
- It guides only the player, and only to the dungeon of the group. The others keep their time.
- **In the panel** by default: a strip under the name of the dungeon, with the arrow, the next step (the flight master,
  the dock, the pass, the door), where it is and how far.
- **A button of the strip lets it loose**: a big arrow without a frame nor a shadow, which is dragged anywhere on the
  screen. It has no buttons there: the right one of the mouse opens a menu with a slider for its size, and what leaves it
  still where it is or puts it back. The arrow flies from one place to the other in 0.28 seconds.
- Loose, it also tells how long the player needs, small and in gray, and it stays when the panel is closed. In the
  panel, it goes with it.
- It turns green when the player looks the right way. In a flight or on a boat there is an icon in its place, and at the
  door it says so.
- A click on it shows the whole way, with the time of each step and the ones already done.
- It points straight at the next step, and does not follow the bends of the road. Near a door that is only known
  roughly, the arrow goes away and it says that the entrance is close.
- It remembers whether it was loose, and where. The options have only two things: whether it is shown, and its size when
  it is loose, from 50 to 200 %.

All of it is done: `UI/GuideStrip.lua`, `UI/Arrow.lua` and `UI/LooseArrow.lua`. How the loose one looks and flies in the
game is still to be seen by the owner.

### Going anywhere, and not only to a dungeon

After the arrow. The owner approved [its prototype](https://claude.ai/artifact/RTUX7bRPce6WZmgDXdUmWw), which only the
owner can open, on 2026-12-30, **with menus** and not with tabs:

- The plaque of the panel always says "Destination", with a picture of what it is and its name (done). Without any it
  says "Choose a destination".
- It works without a group too (done). What the player chooses alone stays, also after logging in again, and ends with
  the group if one came later.
- Its list has "Automatic", and by hand the dungeons, the cities, the towns, each in a menu of its own, and the player
  (done).
- The cities and the towns are the ones of `homes` in the data, named by the game. Only the ones of the faction of the
  player and the neutral ones (done).
- The times and the arrow go to a town as to a dungeon. Who gets there has arrived (done). How near that is, 80 yards
  in a town and 200 in a city, is a guess.
- Its lists open unfolding, in 0.16 seconds: the first one down from the plaque, and the second one out to its side. The
  small arrow of the plaque turns, and what was chosen comes into it. They close at once (done).
- "Automatic" says where it comes from: the finder, for which nobody else needs the addon, the leader, or nothing yet
  (done).
- With "Automatic", what the leader chose by hand is the destination, if both have the addon. Who chooses their own
  keeps it. The message is checked as any other from a player (done). "With you" of the leader is not told: nobody knows
  their way to somebody who moves.

## To be asked to the game

Only the owner can answer these, by trying it. The answer goes to [KNOWLEDGE.md](KNOWLEDGE.md):

- Whether a click anywhere on the panel can ask where who whispers is, as the option offers. The game allows a `/who`
  inside a click, and a press on a window may not count as one.
- How the game answers the button "Where?": in the chat, or in the window of the finder.
- Whether `C_Container.GetItemCooldown(6948)` tells what is left of a hearthstone that was used: until then the time
  that is told with it is only sure when it is ready.
- What `GetBindLocation` says with an inn out of a city.
- Whether it tells the hearthstone of who is near and does not have the addon.
- Whether the addons can talk to each other in combat, inside a dungeon: `/omwparty probe comms`.
- With a mage or a druid, whether it tells the teleports that they learned and their runes.
- Where the teleport to Dalaran arrives, and the exact point in each capital.
- With Reagent Economy, whether it says so, and whether a mage teleports without runes.
- Whether it tells the speed of somebody beside the player: standing, running and on a mount.
- Whether `GetPlayerFacing` is as right on a mount as on foot: `/omwparty probe facing`.
- Whether a warlock inside a dungeon can summon who is out of it.
- Whether the portals of the first days are still beside the docks of Auberdine and Menethil.
- Whether the thresholds of the states, such as when somebody has stopped, are right in a real group: with
  `/omwparty debug` on, and then a `/reload`.
