# What we know of the game

What the game answered, and how good the proof is, so that nothing is tried twice. **Look here before asking the owner
to try something.** What is still to be asked is in the [roadmap](ROADMAP.md#to-be-asked-to-the-game).

## How it is written

Each fact has a proof:

| Proof | It means |
| --- | --- |
| `Solid` | Seen in the game several times and with more than one character, or in two ways that agree |
| `Once` | Seen in the game one time, or with a single character |
| `Read` | It is in the source or in the tables of the client, and nobody has seen it work |
| `Told` | A guide or another source says it |
| `Guess` | We suppose it, and it is still to be tuned |

- Unless a row says otherwise, everything is of **WoW: Forever 1.60.1 (71619)**, the client in English, and was seen on
  2026-12-27 and 2026-12-28.
- The characters were **A**, a night elf druid of level 40 without a mount, and **B**, a dwarf paladin of level 1 in a
  trial account. **C** are two other players of a group, of level 60. The others were always far when they were asked
  for, so nothing here says what the game tells of somebody beside the player.
- The answer to something that was tried goes here in the pull request that uses it: the fact, the proof, how it was
  tried and what it does not cover. **What does not work is noted too.**
- A fact is asked again only if its proof is not enough for what will be built on it, or if the client changed. With a
  new build, the rows that a change of the game can touch get the build they were seen in, until they are seen again.
- No names of players, characters or accounts.

"Source" is the `forever` branch of [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/tree/forever), and
"tables" are the ones of the client in [wago.tools](https://wago.tools).

# The game

This part is good for any addon.

## Where somebody is

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| `UnitPosition` tells north, west and continent of anybody in the group, however far, also on another continent | `Solid` | `probe party` five times, with A, B and two of C | More than three players |
| It does so too for who is in another party of the raid | `Once` | `probe raid`, A and B | A big raid |
| The place of who is far changes every 5 or 6 seconds, in whole yards | `Solid` | `probe watch` three times: one flying, two on foot | |
| `C_Map.GetBestMapForUnit` tells the zone of who is far | `Solid` | With the ones above | The next row |
| **When the player leaves the city where both were, it tells a wider map of who stays there**, who has not moved: from Ironforge, first Dun Morogh, for some 40 seconds, and in Loch Modan only the Eastern Kingdoms, for some 80. Then Ironforge again. Their position is right all the time | `Once` | The debug log on 2026-12-29, build 1.60.1, A flying away and a level 1 standing still. The owner has seen it other times, with Dun Morogh | Other cities, and somebody who moves meanwhile. Undercity and Thunder Bluff have more ways out than the data |
| It tells only the continent of who swims by a coast, also of the player, for 10 to 20 seconds | `Once` | The debug log on 2026-12-29, build 1.60.1, A: twice at the Zoram Strand, and in two flights over the sea of Darkshore | Other coasts |
| Inside a dungeon the player has no place and no map: `UnitPosition` gives only the number of the instance | `Once` | A, in the Stockade | Other dungeons |
| **Who goes into a dungeon has no place nor zone for the others either**, some 5 seconds after they were at its door. When they come out it is told again | `Once` | The debug log of B on 2026-12-31, build 1.60.1.71619, with A in the Stockade: the addon said that A was inside 16 seconds after the door, "maybe inside" after a `/reload` of B, and at the door 6 seconds after A came out | Other dungeons |
| As a loading screen begins, `UnitPosition` can answer with a place where the player was minutes before | `Once` | A, going into the Hall of Thanes | Why |
| The map of a zone never comes back as a cave or a part of a city: the client has no such maps | `Read` | Table `UiMap`: 51 zones, 4 continents, 4 maps apart | |
| `GetPlayerFacing` tells where the player looks, in radians from the north to the left, on every frame. It is the way they go, half a degree off at most | `Once` | `probe facing` on 2026-12-30, build 1.60.1, one character on foot, two tries: a number in 8,709 frames of 8,709, and 36 seconds in a straight line. The player saw the arrow turn smoothly and point to where they began | On a mount, flying, swimming and inside a dungeon |
| `UnitIsVisible` is false for who is far | `Solid` | `probe party` five times | From how many yards |
| `UnitPhaseReason` is nil for who is far, as for the player, so it tells nothing of the distance | `Solid` | `probe party` five times | Somebody beside the player, or in another phase |
| `UnitInRange` is always secret, so it is of no use | `Read` | Source | |

## Who somebody is

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| `UnitLevel`, `UnitClass`, `UnitRace`, `UnitIsConnected` and `UnitIsDeadOrGhost` answer for who is far | `Solid` | `probe party` five times | Whether the last one is right: nobody was dead |
| Asked for no unit, nil, `UnitLevel` is an error and not an empty answer | `Once` | An error that the owner saw as a group ended, on 2026-12-31, build 1.60.1 | The others of the same kind: the source says that none takes nil, except `UnitExists` |
| `UnitClass` also gives the number of the class, as its third value | `Once` | The debug log on 2026-12-29, build 1.60.1, a group of two: 11 for the druid and 2 for the paladin, also far away | The other classes |
| `GetPlayerInfoByGUID` gives class, race, sex and name of who whispers, and the level as the eighth value | `Once` | `probe whisper`, A writing to itself | Somebody else |
| The casts of the others are secret, so a hearthstone cannot be seen without their addon | `Read` | Source: `SecretWhenUnitSpellCastRestricted` | `C_Secrets.GetSpellCastSecrecy(8690)` |
| The auras of the others are secret in combat, and can be missing for who is not visible | `Read` | Source | What they say of a mount |

## How fast somebody goes

In yards per second.

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| On foot, 7 | `Solid` | `GetUnitSpeed` with B, and the 7.14 of A | |
| A night elf, 2 % more: 7.14 | `Once` | A, many times | |
| A druid as a cat with its talent 9.24, and in travel form 9.94, both with the 2 % of the night elf | `Once` | A, many times | Without the talent |
| A went at 10.64 for some 10 seconds, without a mount, in Moonglade | `Once` | `probe watch` | Why |
| The second value of `GetUnitSpeed("player")` is the best speed on foot at that moment, also standing still | `Once` | A, in its three forms | With a mount |
| **`GetUnitSpeed` answers 0, 0, 0, 0 for who is far.** It means unknown, not standing still | `Solid` | `probe party` and `probe watch`, with B and C | Somebody beside the player |
| A mount goes at 11.2 from level 40, and at 14 from level 60 | `Read` | Tables: 60 % and 100 % more | Any mount seen in the game |
| A tauren on foot gets 2 % faster every 5 seconds, up to 60 % (Plainsrunning, 1259918) | `Read` | Table `Spell` | What it does in travel form |
| A Skyborne of the Horde (race 96) gets 15 % faster for 30 seconds, on foot and mounted, every 2 minutes (Skysight, 1259686). For an hour after using it near an elemental convergence it is 30 % (Charged, 1270893) | `Read` | Tables `SpellEffect`, `SpellDuration`, `SpellCooldowns` and `SkillLineAbility` | Any of it seen in the game. The one of the Alliance (95) does not have it |
| The ghost wolf, the aspect of the cheetah and the cat are of level 20, the travel form of 30 and the aspect of the pack of 40 | `Read` | Table `SpellLevels` | |
| `UnitRace` gives the number of the race third, and nothing for who the client has not loaded | `Read` | Source: `UnitDocumentation.lua` | |
| Riding has to be bought, so who has the level may have no mount | `Told` | Guides, and A | How many have one |

## Flights

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| A flight goes at 30 yards per second | `Solid` | 29.9 to 30.3 measured, and 30 of 34 routes within 1.7 % of the length of their path | Flights of the Horde |
| **Four long flights took 37 to 108 seconds more than the shortest chain**: the time is the one of going by Stormwind | `Once` | Ironforge to Lakeshire 309 s, and from Darkshire to Ironforge 333, to Southshore 517 and to Menethil 416 | |
| **A long flight goes only by the flight masters that the player has**, by the shortest way between them. It does not land on them, which saves some 20 seconds on each one | `Once` | The four of above, on 2026-12-31, against the paths of the tables and the 11 flight masters that A had. The legs one after another are 13, 14, 65 and 59 seconds too long, with 1, 1, 3 and 2 flight masters on the way. In nine timed flights it is 22 seconds for each one, from none to 46. With 20 for each one those four are off by 6 to 20 seconds | Kalimdor, and any other character |
| `UnitOnTaxi` is true for the player | `Once` | A | |
| **`UnitOnTaxi` is false for who flies far away** | `Once` | One of C, at 32 yards per second for 10 seconds | Somebody near |
| `IsMounted` is true while flying | `Once` | A | |
| With the flight map open, `C_TaxiMap.GetAllTaxiNodes` tells the flight masters of that continent that are known: state 0 or 1, against 2. With it closed there are none | `Once` | A, in the Eastern Kingdoms: 11 known and 7 not | Kalimdor, and any other character |
| **`isUndiscovered` of `C_TaxiMap.GetTaxiNodesForMap` is of no use:** false for all, known or not | `Once` | A, three times, with the map open and closed | |

## Boats and ways on foot

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| The boat between Auberdine and Stormwind crossed twice in 377 to 386 seconds. It fits a whole turn and both crossings, which the data makes 381 | `Once` | A, one pair of crossings | The other boats |
| Stormwind to the door of the City of Dalaran, flying and running, takes 652 seconds, and 205 to 208 are from Southshore | `Once` | A, without a mount | |
| Eight journeys to the door of a dungeon, in seconds: Stormwind to the Deadmines 207, from there to Gnomeregan 674, to the Hall of Thanes 243, to Uldaman 321, to Dalaran 522, to Shadowfang Keep 149, to Blackfathom Deeps 613 with the teleport to Moonglade, and to the Stockades 762 by boat | `Once` | The debug log on 2026-12-29, build 1.60.1, A on their own and without a mount, in the travel form. What was left from the stone to the door is calculated, in six of them | A lower level, who goes around the monsters, and any other class |
| The flight master of Ironforge to the Hall of Thanes takes about 100 seconds, for 224 yards in a straight line | `Once` | A, on a first visit. The way back, 77 to 119 | Somebody who knows the way |
| From dock to dock, Auberdine to Stormwind takes some 57 seconds, and Stormwind to Auberdine some 53 | `Once` | The debug log on 2026-12-29, build 1.60.1, A aboard, one crossing each way. A place every 10 seconds, so each one can be 5 seconds off | The other boats |
| The boat of Auberdine to Stormwind stays at the dock for at least 63 seconds, and leaves slowly: 62 yards in 10 seconds, 207 in 20, and then some 22 yards per second | `Once` | The debug log on 2026-12-29, build 1.60.1, A aboard | The other boats |
| The meeting stones are there, outside of the dungeons, and it is where groups wait. They are 50 yards from the door in Dalaran, 65 in Shadowfang Keep, 172 in the Deadmines, 187 in Blackfathom Deeps, 330 in Gnomeregan and some 350 in Uldaman | `Once` | Marked by the owner on 2026-12-29, build 1.60.1, standing at each one. In a straight line, to the door of the client | The other dungeons. The owner found none at the Stockades |
| One walks into Riverglades from Redridge, by a fork to the east just before the Burning Steppes, from the Badlands and from the Swamp of Sorrows | `Told` | Three guides, such as [this one](https://www.warcrafttavern.com/forever/guides/how-to-get-to-the-riverglades/). In the ground of the client there is a gentle way in the three places | Whether something shuts them. A way from the Burning Steppes, which is in the ground and in no guide |
| One walks into Mount Hyjal only from Winterspring, by a tunnel at the end of Darkwhisper Gorge, 50.2 83.1 on the map | `Told` | A [guide](https://overgear.com/guides/how-to-get/wow-forever/how-to-get-to-mount-hyjal/). In the ground of the client the only way is there, 9 yards wide, and there is none from Felwood | Whether its gate is always open |
| One walks into Shen'dralas from the south of Desolace, by the Valley of Bones | `Told` | A [guide](https://overgear.com/guides/how-to-get/wow-forever/how-to-get-to-shendralas). In the ground of the client there is a gentle way there. The cave of Mulgore that is beside it does not come out at the other side, and from Feralas there are only cliffs | |
| Nobody walks to Zephras Isle: it is a map of its own | `Read` | Tables `Map` and `UiMapAssignment` | |
| The client has the ground of the whole world, with the buildings, the water and the zone of each piece of 33 yards. What a server places, such as the meeting stones, is not in it | `Read` | The files of the client, read on 2026-12-30 | What is encrypted: some of what is still to come |
| One walks from the harbor of Stormwind into the city by its gate, although the ground of the client has a hole of 26 yards there | `Once` | A, on 2026-12-29 | Other holes like it, which nobody has seen |
| The door of Blackrock Depths is at the bottom of the mountain, over the lava: one gets in by some chains and goes down | `Told` | The owner, on 2026-12-30. The ground of the client has a floor there, 1852 yards from Thorium Point | The time that it takes |
| One gets to the door of the Wailing Caverns by its cave, whose mouth is to the east. In the ground of the client its tunnel is cut for some 12 yards | `Told` | The owner, on 2026-12-30. With the tunnel joined there are 1309 yards from the Crossroads, 495 in a straight line | The time that it takes |
| One swims at 4.72 yards per second, and nobody does it on a mount, so the way by land is better when it is not twice as long | `Told` | What is known of any version of the game: 4.72 against 7 on foot. The ways are looked for with a yard of water as 2.1 of land, and then it counts as 1.48, which is what it takes on foot. For a mount it is 2.37 | The aquatic form of a druid |
| The stones summon nobody: only a warlock can | `Told` | Guides | |
| The boat of Stormwind to Auberdine: the loading screen comes some 29 seconds after it leaves, and takes 4. At the other side it goes at 19 yards per second for 9 seconds, and then slowly, some 20 seconds to the dock | `Once` | The debug log on 2026-12-29, build 1.60.1, A aboard twice. A place every 10 seconds | The other boats |

## Teleports

All of these have a cast of 10 seconds.

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| `C_Container.GetItemCooldown(6948)` tells the hearthstone: 0, 0, 1 when it is ready | `Once` | A, seven times | While it is not ready. The tables say an hour |
| After a hearthstone is used the player stays where they were until the loading screen: they appeared at the other place 9 seconds after `UNIT_SPELLCAST_SUCCEEDED` | `Once` | The debug log on 2026-12-29, build 1.60.1, A, from Ashenvale to Stormwind | A teleport, and another computer |
| Telling somebody as teleporting until they appear at the other place looks right with a hearthstone | `Once` | The owner, on 2026-12-30, build 1.60.1, with the addon of the branch `develop` | A teleport of a mage or a druid |
| `GetBindLocation` gives the name of the area of the inn, in the language of the client | `Once` | A: "Stormwind City" | An inn out of a city |
| The towns and the cities are in the table `AreaPOI`, with their point and the first bit of `Flags`. The other areas of the map do not have it | `Read` | The tables of the client 1.60.1.71619 | Which ones have an inn. Zephras Isle and Powderfuse Port are not there |
| `C_SpellBook.IsSpellKnown` answers false for what is not known | `Once` | A, with 1225490 | True for what is known |
| `C_Item.GetItemCount` counts what is in the bags, and is not secret | `Read` | Source | |
| A mage learns Stormwind (3561), Ironforge (3562), Undercity (3563) and Orgrimmar (3567) at level 20, Darnassus (3565) and Thunder Bluff (3566) at 30, and Dalaran (1297659) at 50. **Dalaran is only for the Alliance** | `Read` | Tables `SpellLevels` and `SkillLineAbility`, whose races for Dalaran are the ones of Stormwind | |
| The teleport to Stormwind arrives in the tower of the mages, and not beside the flight master | `Told` | The owner, and a [wiki](https://warcraft.wiki.gg/wiki/Portal_(spell)). It was not measured | The exact point |
| In the other capitals it arrives where its portals are taught: Mystic Ward, Temple of the Moon, Magic Quarter, Valley of Spirits and Spirit Rise | `Told` | A [wiki](https://warcraft.wiki.gg/wiki/Portal_(spell)) says that one arrives near who teaches them, and a [guide of Forever](https://www.warcrafttavern.com/forever/guides/mage-portals/) says where they are | The exact points, and where in Dalaran |
| The one of a druid arrives in Moonglade at 7993, -2680 | `Once` | A was there in `probe party`, and it is 341 yards from the flight master of the druids: 48 seconds, and 49 were timed | |
| Each one takes a Rune of Teleportation (17031), and a portal takes a Rune of Portals (17032) | `Read` | Table `SpellReagents` | |
| A druid learns Moonglade (18960) at level 10. It takes no reagent and has no cooldown | `Read` | Tables | |
| The client does not say where a teleport arrives: the server decides it | `Read` | Table `SpellEffect`: the target of all of them is a place of the server | The point where each one arrives |
| Astral Recall (556) of a shaman is of level 30, with 15 minutes of cooldown | `Read` | Tables | |
| Ritual of Summoning (698) is of level 20, and takes the warlock and two more of the group, out of combat | `Read` | Its text in the client | Whether it takes a soul shard, and whether it works from inside a dungeon |
| `C_IncomingSummon.IncomingSummonStatus` answers 0 for who has no summon, also far away | `Solid` | `probe party` five times | 1 pending, 2 accepted and 3 declined: only read |

## Legacy

The perks that a character chooses in three trees: 1187 for professions, 1188 for adventure and 1189 for
resourcefulness. Two guides say that a character has 16 points at most.

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| Reagent Economy (1225503): the abilities of the class take no reagent that a vendor sells | `Read` | Tables, tree 1189 | That a mage teleports without runes |
| Frequent Flier (1225490): flights are 20 % faster and cheaper | `Read` | Tables, tree 1188. A does not have it | A flight with it, and `IsSpellKnown` answering true |
| The Quick and the Dead (1225500): who is dead goes faster | `Read` | Tables, tree 1189: 10 % for each of its 2 points | |
| Mount Up (1225498) and Second Home (1225494) exist, but **are in no tree**: nobody can have them | `Read` | Tables | A later version. Two places of each tree say "to be added" |

## Messages between addons

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| They work in a group, by `PARTY` and by whisper, outside a dungeon and out of combat | `Once` | `probe comms`, A to B | In combat |
| From inside a dungeon too, to who is outside, by `PARTY` and by whisper. None was lost | `Once` | `probe comms` on 2026-12-31, build 1.60.1.71619, A in the Stockade and B out of it: the 46 that A sent while B listened. The message of the hearthstone came as well | From outside to inside, as B is a trial account. In combat, and with a boss |
| A whisper arrives if it is sent to the name and the surname with a space between them, and also with a hyphen | `Once` | The same | |
| In a raid, `RAID` reaches the other parties and `PARTY` does not | `Once` | `probe raid`, A to B | More than two players |
| **A trial account cannot send, and is not told:** the game answers 0, as if it had worked, and nobody hears it | `Once` | `probe comms` and `probe raid`, B to A | |
| 60 messages in a minute are accepted | `Once` | The same | Where the limit is |
| **`AreOutgoingAddonChatMessagesRestricted` is always true**, also when they work | `Solid` | A and B, nine times | |
| `UnitIsGroupLeader` can be hidden where the game hides who the others are, so the last leader known is kept. `PARTY_LEADER_CHANGED` comes when it changes | `Read` | `UnitDocumentation.lua` and `PartyInfoDocumentation.lua` | Inside a dungeon, and when the leader disconnects |
| What the player sends to the group comes back to them | `Once` | The same, A | |

## The finder and who whispers

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| A listing says where its leader is with the name of a zone or of a dungeon, in the language of the client | `Once` | `probe lfg` four times: of 240 listings, 228 a zone, 9 a dungeon and 3 "Dalaran", which has no map | Other languages |
| An addon can write in the rows of the finder, and the game blocks nothing | `Once` | `probe finder`, 57 rows | Pressing "Send Message" and "Group Invite" then |
| **A `/who` that the player types does not send `WHO_LIST_UPDATE`** while its window is closed | `Once` | A | How the answer comes |
| No restriction is on outside a dungeon. In the Stockade only the one of the map (4) is, and the group could still be read | `Once` | `probe env`, A | In combat, and with a boss |

## What an addon can draw

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| The corners of a texture can be moved one by one, with `SetVertexOffset`: 1 is the top left one, 2 the bottom left, 3 the top right and 4 the bottom right. Copies of one, moved so, look like a thing with thickness | `Once` | The arrow of the panel, on 2026-12-30, build 1.60.1, two screenshots of the owner | What seven copies take on every frame |
| An image more than twice as big as it is drawn has jagged edges, when it is a `TGA`: one of 128 pixels in some 50 | `Once` | The same, and a drawing that shrinks it by picking the nearest points looks as it does | |
| An image in the format of the game (`BLP2` with DXT5), with its smaller sizes inside, is read from an addon. One of 128 pixels looks at 32, 64, 96 and 128 as the two `TGA` of the arrow did, with a quarter of the weight | `Once` | Both turning side by side, on 2026-12-31, build 1.60.1, a screenshot and the word of the owner | The icons of the states, which are several in one image. DXT1, which RolePing uses for its icons and the owner sees well there |
| A menu of the game can have a control inside, such as a slider: `CreateTemplate` with the name of its template, and `AddInitializer` to prepare it. The game uses the frame again, so `AddResetter` has to undo it | `Read` | `Blizzard_Menu`, and the level range of `LFGList.lua` | Seen working |
| Nobody can animate a menu of the game: its frame refuses `CreateAnimationGroup`. Its size and its alpha can change on each frame, from an `OnUpdate` of a frame attached inside in `Generate` | `Read` | `Compositor.lua` and `Menu.lua` of `Blizzard_Menu` | Seen working, also in a menu that scrolls |

## What an addon takes

| Fact | Proof | How it was tried | Not covered |
| --- | --- | --- | --- |
| The game measures each addon by itself, with `C_AddOnProfiler`: the average since it was opened, the worst frame, and how many went over 1, 5, 10, 50 ms and more. No option has to be turned on | `Read` | `Blizzard_APIDocumentationGenerated`, branch `forever`, 2026-12-30 | What it says of a real group |
| The memory is only known after `UpdateAddOnMemoryUsage`, which counts every addon | `Read` | `Blizzard_AddOnList` and `Blizzard_PerformanceBar`, the same day | How long it stops the game |

# OMW?

Numbers of the addon that decide what is told, and what they are worth. Each one is a named constant with its comment.

| What | Proof | Why | Where |
| --- | --- | --- | --- |
| The way on foot is from the shortest one on the ground, on a good day, to 1.3 times it on a bad one | `Guess` | What was walked in the eight journeys of 2026-12-29 is 1.05 times the shortest way, and 1.29 times a straight line. Of their readings, 94 of each 100 are right, as many as before with a straight line. All of them are of A, who goes straight because of their level | `Core/Estimate.lua` |
| Half of the ways on foot are more than 1.18 times a straight line, and one of each ten more than 1.8 | `Read` | Measured in the ground of the client on 2026-12-30, towards 233 points. Squares of 200 yards are off by 1% in half of the cases and by 6% in one of ten | `Data/Ground.lua` |
| On a bad day somebody loses a fifth of the way, up to three minutes, and waits 0.8 of the longest wait for a boat. On a good one they wait 0.25 | `Guess` | The one boat that was waited for fits. Nobody else was timed | `Core/Estimate.lua` |
| Almost anybody has a mount from level 45, uses the form of their class from 20, and a teleport 10 levels after learning it | `Guess` | A uses all of it at level 40, and would also at a lower one | `Core/Estimate.lua` |
| From level 20 a shaman and a druid go at 9.8, and a hunter at 9.1 | `Read` | The travel form of a druid is of level 30 | `Core/Estimate.lua` |
| Everybody has the flight masters of the capitals, of the lands where they were, and of the zones 5 levels below theirs. Nobody has the ones of a zone more than 5 levels above, unless they were seen in it | `Guess` | A, at level 40, had all the ones of the Eastern Kingdoms up to a zone of level 36, and none from 41. The owner says that beyond some levels only who made the effort of going there has them. Nobody else was asked. It is only for who did not open the flight map of that continent, or does not have the addon | `Core/Estimate.lua` |
| The level of a zone is under the one of 9 of each 10 of its places | `Read` | `AreaTable.ExplorationLevel`. The row of a zone says 0, and the cities, Mount Hyjal, Shen'dralas and Zephras Isle have none | `tools/data/zones.mjs` |
| Whoever flies goes where the whole way takes 1.25 times the best one and a minute more, at most. A flight that nobody saw leave is 1.5 times a straight line | `Guess` | The five flights of A that the debug log has whole: the real time was in the range in all of their places | `Core/World.lua` |
| A crossing takes 8 seconds more than what is sailed at full speed, and a boat stays 20 seconds more in a dock than what its route says | `Guess` | With both the one boat that was timed fits: 50 and 60 seconds for the crossings of 57 and 53, and 271 for the whole turn | `tools/data/boats.mjs` |
| The passes between zones | `Read` | On 2026-12-30 each one was compared with where the ground of the client goes from one zone to the other. Twenty were moved there, by 29 to 304 yards. The owner looked at some of them on a map and agreed to all. The others were less than 50 yards away, or were left where the owner knows the road: Ashenvale and Durotar to the Barrens. The seven to Riverglades, Mount Hyjal and Shen'dralas were found in that ground and the owner knows them. On 2026-12-29 four crossings were 48 to 90 yards from two of them, and other five showed three that were missing | `tools/data/manual.json` |
| From level 30 anybody takes the shortcut from Dalaran down to Silverpine | `Guess` | A crossed it at level 40. The owner doubts that a level 20 would | `Core/Estimate.lua` |
| The player is guided with 1.15 times the shortest way on foot, half of the longest wait for a boat, and the flight masters that they have, or the ones that almost anybody of their level has while the game did not tell. A pass, the tram or a portal is reached at 40 yards, and a door that is only known roughly has no direction from 200 | `Guess` | Between the good day and the bad one. Nobody has followed it in the game | `Core/Estimate.lua`, `Core/World.lua`, `Core/Guide.lua` |
| Somebody has stopped after 20 seconds | `Guess` | With 45 it seemed not to notice. Not tried in a real group | `Core/Status.lua` |
| Who goes at 20 yards per second or more is flying or in a boat | `Read` | The fastest mount goes at 14, and a flight at 30 | `Core/Status.lua` |
| Who leaves a dock where they waited at 12 yards per second or more is on the boat | `Guess` | It was right in the crossing where it was tried. Who goes away with the fast mount, at 14, would be taken for it for some seconds | `Core/Status.lua` |
| The doors with `isMeasured` | `Once` | Marked or walked through in the game | `tools/data/manual.json` |
| The doors with `isRough` | `Told` | The point of the map of several guides | `tools/data/manual.json` |
