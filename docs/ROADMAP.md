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

### The world

- **Remembering how long the flights of the player take**, to tell the next ones with a narrower range. An idea, to be
  looked at: today the times come from the length of each flight in the game.
- **Dungeons without a door:** Karazhan Crypts, Demon Fall Canyon and the service entrance of Stratholme.
- **Doors that are only known roughly**, so nobody is told to be at them: Maraudon, Dire Maul, The Drowned City,
  Blackmaw Hold, Alcaz Prison, Excavation Site: Wetlands, Ruins of Lordaeron, The Shaper's Terrace and Krol'dok
  Stronghold. Walking in through one with the addon makes it exact.
- **Zones that nobody knows how to walk to:** Riverglades, Mount Hyjal, Shen'dralas and Zephras Isle.

### Publishing

- The steps that only the owner can do: [Before the first version](RELEASING.md#before-the-first-version).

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

Only the owner can answer these, by trying it:

- Whether a click anywhere on the panel can ask where who whispers is, as the option offers. The game allows a `/who`
  inside a click, and a press on a window may not count as one.
- How the game answers the button "Where?": in the chat, or in the window of the finder.
- Whether it tells the hearthstone of who is near and does not have the addon.
- Whether the addons can talk to each other inside a dungeon: `/omwparty probe comms`.
- Whether the thresholds of the states, such as when somebody has stopped, are right in a real group: with
  `/omwparty debug` on, and then a `/reload`.
