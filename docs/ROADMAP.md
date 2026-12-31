# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

How a version is published is in [RELEASING.md](RELEASING.md). Whatever changes how something looks or moves needs a
prototype that the owner approves before it is coded.

## After 1.0.0

### Languages

- **Somebody who speaks them has to review French, German, Portuguese and Italian.** They were written with the words of
  the client, and nobody has read them in the game.
- **Russian**, if somebody can review it. Korean and Chinese are for later.

### How long each one needs

The owner decided on 2026-12-29 to tell a **likely range**, such as "10-20 min", which can be wrong now and then: the aim
is one time out of ten. It is told since then, and only one player was timed. Each step is a pull request, or a few:

1. **Tune the likely range** with the journeys of somebody of a low level, who goes around the monsters.
2. **What each addon knows of its player**, told to the group: their speed, flight masters, teleports with their
   reagents and Legacy.
3. **A warlock who can summon** at the door, or beside the player, with two more. Needs a prototype.
4. **The speed that is seen** of who does not have the addon. With a likely range it changes little, and it can take the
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
- Whether the flight map opens with the click that learns a new flight master, or only with the next one. Until it opens,
  the addon does not know that the player has it.
- What the flight map says of a flight master that the player has and no flight goes to from there.
- Whether a character that was created with the name of a deleted one starts with nothing.
- With a mage or a druid, whether it tells the teleports that they learned and their runes.
- Where the teleport to Dalaran arrives, and the exact point in each capital.
- With Reagent Economy, whether it says so, and whether a mage teleports without runes.
- Whether it tells the speed of somebody beside the player: standing, running and on a mount.
- How near a town is when one has arrived. It is told at 80 yards of a town and at 200 of a city, which is a guess.
- Whether `GetPlayerFacing` is as right on a mount as on foot: `/omwparty probe facing`.
- Whether a warlock inside a dungeon can summon who is out of it.
- Whether the portals of the first days are still beside the docks of Auberdine and Menethil.
- Whether the thresholds of the states, such as when somebody has stopped, are right in a real group: with
  `/omwparty debug` on, and then a `/reload`.
