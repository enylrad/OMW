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

1. **Tune the likely range** with the journeys of somebody of a low level, who goes around the monsters. And in the
   finder, look from where the people of a zone are, and not from its farthest corners.
2. **The long flights of the player**, by the flight masters that they know. Their latest is up to 108 seconds short.
3. **A latest for who is flying.**
4. **The ground where it is worst:** a short list with the real yards from a flight master to a door, such as the ones of
   Maraudon and Wailing Caverns. A boat stays about 16 seconds in each dock, and not 24.
5. **What each addon knows of its player**, told to the group: their speed, flight masters, teleports with their
   reagents, Legacy and hearthstone. The hearthstone is told apart from the range. Needs a prototype.
6. **A warlock who can summon** at the door, or beside the player, with two more. Needs a prototype.
7. **The speed that is seen** of who does not have the addon. With a likely range it changes little, and it can take the
   travel form of a druid for a mount, so it goes last and only if the record of the journeys asks for it.

The whole terrain of the game, with the real yards from everywhere, is **put off** since 2026-12-29: it is some 430 MB to
read, and in a simulation it only took the range from 9.3 to 8.3 minutes wide. It is worth it if the record says that the
ground is the largest error left.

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
- **Zones that nobody knows how to walk to:** Riverglades, Mount Hyjal, Shen'dralas and Zephras Isle.

### Publishing

- **Pictures of the game** in the gallery of CurseForge, with the names of the players covered.

## After 1.0.0

### Raids

Whether it helps who leads a raid is still to be seen. The game tells already who is offline and in which zone each one
is. What it does not tell is when the raid can start, who is not coming, and who to summon first: the ones who need
longest. To be asked to somebody who leads raids before anything is written.

- Today the panel is not there in a raid, and the addon sends nothing.
- The game tells the position and the zone of somebody in another party of the raid and on another continent.
  It changes every 5 or 6 seconds, as in a group. The messages of the addon reach the other parties by the channel
  `RAID`, and not by `PARTY`. Only two players were there: a big raid is still to be tried.
- The panel would be bigger and simpler, with little text. It would change by itself, with an animation, when the group
  becomes a raid or stops being one.
- **Forty players must not be too much**, on the screen or in the messages: they do not all answer at once, and nothing
  is repeated that a raid does not need.
- The doors of the raids are not in the data.

## To be asked to the game

Only the owner can answer these, by trying it. The answer goes to [KNOWLEDGE.md](KNOWLEDGE.md):

- Whether a click anywhere on the panel can ask where who whispers is, as the option offers. The game allows a `/who`
  inside a click, and a press on a window may not count as one.
- How the game answers the button "Where?": in the chat, or in the window of the finder.
- Whether it tells the hearthstone of who is near and does not have the addon.
- Whether the addons can talk to each other inside a dungeon: `/omwparty probe comms`.
- With a mage or a druid, whether it tells the teleports that they learned and their runes.
- Where the teleport to Dalaran arrives, and the exact point in each capital.
- With Reagent Economy, whether it says so, and whether a mage teleports without runes.
- Whether it tells the speed of somebody beside the player: standing, running and on a mount.
- Whether a warlock inside a dungeon can summon who is out of it.
- Whether the portals of the first days are still beside the docks of Auberdine and Menethil.
- Whether the thresholds of the states, such as when somebody has stopped, are right in a real group: with
  `/omwparty debug` on, and then a `/reload`.
