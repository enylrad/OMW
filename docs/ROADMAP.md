# Roadmap

What is still to be done, and only that. A pull request that finishes something here takes it out, and what the owner
wants for later is added. What is done is told in the [changelog](../CHANGELOG.md).

The order is the one of the versions. Nothing is published before 1.0.0: see [RELEASING.md](RELEASING.md). Whatever
changes how something looks or moves needs a prototype that the owner approves before it is coded.

## 0.3: sharing between addons

Whoever has the addon tells their group what the game does not say of the others.

- **Hearthstone and teleports.** That somebody is using one, and where it takes them. Their own addon knows it.
- **Worn gear.** How worn it is, and if something is broken, in the help of their line. Still to be decided: from how
  much it is worth telling.

## Before 1.0.0

### The panel

- **A page in Options > AddOns.** The addon has to go on working without touching it. What it could have:
  - Whether the panel opens with the finder.
  - Asking where who whispers is without a click on "Where?". The game only allows a `/who` inside a click or a key of
    the player, so it would have to go with another click of theirs. It also changes a promise of the addon.
- **An arrow that makes the panel wider**, with an animation. The prototype is a page that can be touched, with slow
  motion and two or three ways to compare.
- **The first letter of each state** in upper case.

### Languages

- **French, German, Portuguese and Italian.** Russian too if somebody can review it. Italian only if the client of
  Forever has it, which is not known yet. Korean and Chinese are for later.
- They come after the texts of 0.3 are finished, each one reviewed by somebody who speaks it.
- Before that, reading the answer of a `/who` has to understand the formats of the game with positions, such as `%1$s`,
  and the longest texts have to fit in the panel.

### The world

- **Dungeons without a door:** Karazhan Crypts, Demon Fall Canyon and the service entrance of Stratholme.
- **Doors that are only known roughly**, so nobody is told to be at them: Maraudon, Dire Maul, The Drowned City,
  Blackmaw Hold, Alcaz Prison, Excavation Site: Wetlands, Ruins of Lordaeron, The Shaper's Terrace and Krol'dok
  Stronghold. Walking in through one with the addon makes it exact.
- **Zones that nobody knows how to walk to:** Riverglades, Mount Hyjal, Shen'dralas and Zephras Isle.

### Raids

The last thing before publishing.

- Today the panel is not there in a raid, and the addon sends nothing.
- To be decided: how many lines fit, whether to show everybody or only who is missing, and the doors of the raids.
- To be asked to the game: whether it tells the position of the others as it does in a group.

### Publishing

- The steps that only the owner can do: [Before 1.0.0](RELEASING.md#before-100).

## To be asked to the game

Only the owner can answer these, by trying it:

- How the game answers the button "Where?": in the chat, or in the window of the finder.
- Whether the addons can talk to each other inside a dungeon: `/omwparty probe comms`.
- Whether the thresholds of the states, such as when somebody has stopped, are right in a real group: with
  `/omwparty debug` on, and then a `/reload`.
