# dps_npc

The shared core for DPS NPC scripts, for Qbox servers on FiveM for GTAV Enhanced.

**Status:** Starts clean on the DPS test server. Not yet tested in game.

## What it is for

Four DPS scripts put NPCs in the world: recurring criminals, gang crews, ambient peds to loot,
and talking characters. Each kept its own gang list, its own idea of what is in a ped's pockets
and its own ped count. `dps_npc` is the one place for those things.

| Part | What it gives |
|---|---|
| Gang list | One list of gangs, with every old name resolving to one id |
| Roster | The 25 recurring characters, and whether each is around, jailed or dead |
| Registry | Which peds a DPS script manages, who owns each, and who is busy with it |
| Pockets | One generator, so a ped carries the same things whoever looks |
| Alerts | Police calls about NPCs, rate limited by area |
| Life | NPCs that behave like people: a role, a stance, and small things done once |
| Streets | A neighbourhood full of people who change with the hour. First one: Little Italy |
| Budget | One ped count for an area and one for the server, shared by every NPC script |

Apart from the streets it does nothing visible by itself: a script has to hand it a ped. It draws nothing and has no database table.

```lua
-- A script that spawned a gang member tells the others about it:
exports.dps_npc:Register(netId, { type = 'gang_member', gang = 'ballas' })

-- A script that loots asks once, and hands out what it gets:
local items = exports.dps_npc:ClaimPockets(netId, source)
```

## Install

1. Put this folder in your server's `resources`.
2. `ensure dps_npc` after `ox_lib`, `ox_inventory` and `dps_core`, and before the NPC scripts.
3. Look for this line in the console:

```
[dps_npc] v0.1.0 ready: 8 gangs, 25 characters, 18 pocket categories
```

Needs `ox_lib`, `ox_inventory` and `dps_core`.

## Settings

In `server.cfg`. Both are read each time a script asks for budget, so a change needs no restart.

`dps_npc_area_cap` is the most NPC script peds in one area (within 150 m). `dps_npc_total_cap` is the most on the whole server.

```cfg
set dps_npc_area_cap 12
set dps_npc_total_cap 60
```

## The staff command

| Command | What it does |
|---|---|
| `/npcstatus` | Staff only (`group.admin`). Shows the registered peds, the budget in use and the characters away. |

## The calls

Most calls that can fail return `false` or `nil`, and then the reason as a second value. `Get` and `IsManaged` give no reason, and `BudgetRequest` answers with `granted = 0`:

```lua
local ok, reason = exports.dps_npc:Register(netId, info)
```

**Who is calling is read from the call.** The owner of a ped, the holder of a busy ped and the
owner of a budget ticket are the resource that made the call. A script cannot act under another
script's name.

**A player's game cannot reach the server calls.** There is no net event in this resource.

### Server: the registry

| Call | Returns | What it does |
|---|---|---|
| `Register(netId, info)` | `true` or `false` | Registers a ped, or updates it when the same resource calls again |
| `Get(netId)` | a table, or `nil` | What is known about a registered ped |
| `IsManaged(netId)` | `true` or `false` | Has a DPS script registered that ped? |
| `SetBusy(netId, by?)` | `true` or `false` | Holds a ped for the calling resource. `by` is a short name for what it is held for. |
| `ClearBusy(netId)` | `true` or `false` | Lets it go. Only the holder or the owner may. |
| `Remove(netId)` | `true` or `false` | Takes a ped off the registry. Only the owner may. |

`info`:

| Field | Meaning |
|---|---|
| `type` | What kind of NPC it is, as a short name, for example `'gang_member'`. Needed. |
| `gang` | A gang id, or any name that gang has gone by |
| `characterId` | A recurring character's id. Their gang is filled in when `gang` is left out. |
| `lootable` | `false` to keep its pockets shut. Default `true`. |
| `friskable` | `false` to refuse a frisk. Default `true`. |
| `lootProfile` | A pocket category, for example `'business'`. Left out, the gang or the model decides. |

- The ped must exist, be a ped and not be a player.
- A ped is taken off by itself when it leaves the game, and when the resource that registered
  it stops. A resource that stops also lets go of every ped it held.
- A registered ped carries a state value, `dps_npc`, for a player's game to read: `owner`,
  `type`, `gang`, `characterId`, `lootable`, `friskable` and `busy`. It is a copy. The server
  never reads it back.

### Server: pockets

| Call | Returns | What it does |
|---|---|---|
| `Pockets(netId)` | a list, then `true` once emptied | What the ped was carrying. The same answer every time. |
| `PeekPockets(netId)` | a list, or `nil` | What is in them right now, for a frisk. Takes nothing. |
| `ClaimPockets(netId, src)` | a list once, then `nil` | Empties them. The caller hands the items out. |

A list is `{ { name = 'wallet', count = 1 }, ... }`.

- Works for any ped that is not a player. It does not have to be registered.
- Pockets are made the first time anyone asks, and kept until the ped leaves the game.
- One or two different things, one of each.
- The category comes from the ped's `lootProfile`, else `'gang'` when it has a gang, else from
  its model, else `'default'`.
- Never in a pocket: weapons, ammunition, drugs, armour, phones, laptops, bank cards, marked
  bills, casino chips and medical kits. Also nothing the inventory does not know, and nothing
  heavier than 500 g.
- `ClaimPockets` gives the items once. Whether they were claimed is kept on the server only, so
  it cannot be claimed twice, also not after `Remove`. The mark is in memory: a restart of
  `dps_npc` forgets it.
- `ClaimPockets` refuses a ped registered with `lootable = false`, and one held by another
  resource. `PeekPockets` refuses one registered with `friskable = false`.
- `ClaimPockets` believes its caller. Check first that the player is next to the ped and may
  take from it.
- The tables are in `data/pockets.lua` and load on the server only.

### Server: alerts

| Call | Returns | What it does |
|---|---|---|
| `Alert(call)` | call id, or `false` | Raises a call through `dps_core`, unless that part of the map has had its share |

`call` is what `exports.dps_core:Dispatch` takes. `coords` is needed. `priority` 1 is the most
urgent, and 3 is used when it is left out.

The map is cut into squares of 200 m. One square gets at most 3 calls in 10 minutes, and at
least 2 minutes apart.

### Server: budget

| Call | Returns | What it does |
|---|---|---|
| `BudgetRequest(areaKey, coords, count)` | `{ granted = n, ticket = id }` | Asks for room to spawn `count` peds. Grants as many as fit. |
| `BudgetRelease(ticket, count?)` | `true` or `false` | Hands a ticket back, or `count` peds of it |
| `BudgetStatus()` | a table | The budget in use, by resource and by area |

- `granted` can be less than asked, or 0. With 0 there is no ticket.
- An area is every ticket with the same `areaKey`, and every ticket within 150 m of `coords`.
- A ticket belongs to the resource that asked. Its tickets are taken back when it stops.

### Server: recurring characters

| Call | Returns | What it does |
|---|---|---|
| `IsCharacterAvailable(id)` | `true` or `false` | Is the character around? `false` comes with `'jailed'` or `'dead'`. |
| `SetCharacterJailed(id, minutes)` | `true` or `false` | Jails the character for that long |
| `SetCharacterDead(id, minutes)` | `true` or `false` | The character is dead for that long |
| `ActiveCharacters()` | a list of ids | The characters who are around right now |

- `minutes` is a whole number from 1 to 10080, which is one week.
- Kept in memory only. A restart brings everyone back.
- Jailing is reported through `dps_core` as `npc.character_jailed`, and a return, from jail or
  from death, as `npc.character_released`.

### Client

| Call | Returns | What it does |
|---|---|---|
| `RegisterLocal(entity, info)` | `true` or `false` | Registers a ped that exists only on this player's game |
| `RemoveLocal(entity)` | `true` or `false` | Takes it off. Only the owner may. |
| `IsManaged(entity)` | a table, or `nil` | What is known about a ped: the local entry, or the `dps_npc` state value of a networked ped |

- `info` is the same as for `Register`, but `lootProfile` is not checked here.
- A ped that exists only on one game has no pockets. Those are kept on the server.
- An entry goes when its ped is gone, and when the resource that registered it stops.

### Client: people who behave like people

```lua
exports.dps_npc:Live(ped, { role = 'commuter', seed = 4711 })
```

| Call | Returns | What it does |
|---|---|---|
| `Live(ped, who)` | `true` or `false` | The ped rests in a stance, and every few seconds does something small once |
| `Rest(ped, keep)` | `true` or `false` | Stops it and takes away what is in their hands. Call it before the ped walks or is hidden. With `keep` a broom or a cup stays in the hand; call `Live` again after the walk. |
| `Act(ped, name)` | milliseconds, or `false` | Does something now, once: `machine` (choose, pay, take the ticket) or `buttons` (a drinks machine) |
| `IsLiving(ped)` | `true` or `false` | `true` once the ped is in the stance: the moment to show somebody made out of sight |

- Roles: `waiter`, `kid`, `mob` (nothing in hand, so it is safe on a networked ped), `diner` (as `talker`, on a seat), `waiting`, `commuter`, `tired`, `tourist`, `hustler`, `clerk`, `guard`, `seated`, `info`
  (at a desk), `sweeper` and `cleaner` (with a broom), `coffee`, `reader` (looks up at a board), and
  `talker` for two people with the same `seed` and `side` 1 and 2, who take turns to speak.
- What comes when is rolled from `seed` and the server's clock. Give the same seed in every
  player's game and everybody sees the same, with nothing sent over the network.
- People within 25 m of each other do not start the same thing within 6 seconds, and at most
  two of them are on the phone. Somebody who comes near later can see one small move differ until
  the next two-minute round.
- The stances, moves and roles are in `data/life.lua`. Their lengths and the legs were measured
  in the game's own files, so nobody stands in a sitting pose.
- It only plays animations. Placing the ped on the floor or the seat is up to the script.

### Streets

A street is a neighbourhood with people of its own. The first is Little Italy, for the
`ykn_little_italy` map: `data/streets/little_italy.lua` says who, where and when, and
`little_italy_ways.lua` holds 521 measured points people can walk over.

| Game time | Who is out |
|---|---|
| 2 AM to 7 AM | About 10, men mostly from the mob list |
| 7 AM to 11 AM | About 29 to 40 |
| 11 AM to 8 PM | About 60, with a family at one long table, two kids, and the restaurant terrace busy |
| 8 PM to 10 PM | About 58 to 62: the terrace at its fullest and the first people at the club door |
| 10 PM to 2 AM | About 34, with a line at the club door |

- The restaurant terrace has ten tables, one of them the boss's. `restaurant` in each time of day says how many are taken;
  a busboy and a waitress go round them.
- The restaurant on the square works the same way with `square`: ten pairs of seats, a waiter and a waitress.
  `square` is the number of pairs, `squareAlone = 1` adds somebody on their own: 9 guests by day, 11 in the evening.
- Twenty regulars come at their own hours, the same faces every day: four old men at cards, a
  grandmother, a woman on a bench, a food truck vendor, a waiter, a busboy, a waitress, a hostess, a bartender, two men at the way in, a street sweeper, and a boss at his own table with his lieutenant and a guard. Everybody else changes with the time
  of day, and every five minutes while nobody is within 230 m.
- Clothes, faces and colours differ each time. A regular keeps the face and changes clothes every game day.
- From 8 PM to 7 AM two or three women work the curb, never while the kids are out.
- Nobody is out twice, and nobody looks like a member of the crew in `dps_gangwars`.
- The server sends one list. Every game makes the people itself, within 62 m of the player, from
  the same seed and clock, so all players see the same person in the same place.
- `noScenarios` in the data is the box where the game may not put its own standing people: their places belong to
  the old map and are inside walls or under the ground now. People walking by are not touched.
- Somebody who stands still for 3.5 seconds while walking takes another way, then goes off down the street, then fades out. Somebody who falls is
  taken away at once and that place is not used again; the game log says where.
- A person is made hidden, set on the floor or the seat, checked, and only then shown.
- When a player within 130 m of the middle has a gun out, everybody within 60 m of it runs. They come back 90
  seconds after the last gun was seen. The server checks the gun and the place itself.
- Rain: in `RAIN` and `THUNDER` everybody looks up, and 10 to 32 seconds later hurries to the nearest roof, at most
  122 m (400 ft) on foot. `little_italy_rain.lua` holds 115 measured places. Two in three hold their arms over their head on the way. Whoever finds none goes home, the family always. Nearly half
  of the walkers and the women at the curb put up an umbrella. Guards and the food truck stay. When it is dry again
  they walk back to their table or corner. The server reads the weather from `night_natural_disasters`; without it
  there is no rain for the street. To try it: `/weather RAIN`.
- The two kids are only there by day, one beside a parent and one playing next to the family's table.
- The models include add-on and replaced peds of the DPS server. Change the lists for another server.

### Both sides: the data

Loaded as the global `DpsNpc`. To use it, add the files to your manifest:

```lua
shared_scripts {
    '@dps_npc/shared/util.lua',
    '@dps_npc/shared/gangs.lua',
    '@dps_npc/shared/roster.lua',
}
```

| Name | What it is |
|---|---|
| `DpsNpc.Gangs` | The gangs by id: `ballas`, `vagos`, `families`, `triads`, `lost_mc`, `marabunta`, `cartel`, `mob` |
| `DpsNpc.GangId(name)` | The id for any name a gang has gone by, such as `'lostmc'` or `'Lost MC'`. `nil` when unknown. |
| `DpsNpc.Territories` | Empty for now |
| `DpsNpc.Roster.pool` | The 25 recurring characters |
| `DpsNpc.Roster.personalities` | How each personality behaves |
| `DpsNpc.Roster.GetById(id)` | One character |
| `DpsNpc.Roster.GetByName(firstname, lastname)` | One character |
| `DpsNpc.Roster.GetBySpecialty(specialty)` | A list of characters |
| `DpsNpc.Roster.GetIntelSources()` | The characters who can give intel |
| `DpsNpc.Roster.GetPersonality(name)` | One personality |
| `DpsNpc.Roster.GetByArea(area)` | The characters who live in that part of the map |
| `DpsNpc.Roster.GetCount()` | How many characters there are |

A gang has `label`, `aliases`, `models`, `vehicles`, `weapons`, `scenarios`, `combatStyle`,
`corners` (does it stand on street corners) and `driveBys` (does it do drive-bys). The Italian
Mob has no `combatStyle` yet and its `models`, `vehicles`, `weapons` and `scenarios` are empty
lists, so check a list has entries before picking from it.

## Credit

- The recurring characters come from [dps-badpeds](https://github.com/DPS-Enhanced/dps_badpeds).
- The gang data comes from [dps-gangwars](https://github.com/DPS-Enhanced/dps_gangwars).
- The loot categories come from [dps-lootpeds](https://github.com/DPS-Enhanced/dps_lootpeds),
  which is based on [mh-lootpeds](https://github.com/MaDHouSe79/mh-lootpeds) by MaDHouSe,
  GPL-3.0.

## Recent changes

- **0.6.11** Walking into Little Italy costs less: a chair that has not loaded is not felt for again and again, and the work is spread over more frames. Not seen in game yet.
- **0.6.10** The clock moved to `dps_core` (0.10.0 or newer), so other scripts can use the same one.
- **0.6.9** The street goes by the time players see, `/noon` and `/time` included. Before, it kept its own clock. More of our own people out late at night (about 20), at night (38) and in the morning (30 to 41). Not seen in game yet.
- **0.6.8** The game makes fewer people and cars of its own: 60 percent in the city, and on our streets no people and a third of the cars, parked cars too. The switch of 0.6.7 did not stop them all, so it is gone. Not seen in game yet.
- **0.6.7** The game makes no people of its own on our streets. Before, its doubles of our people were deleted every three seconds and it kept making new ones, each a new networked entity for the server. Now it is switched off once when you come near, and on again when you leave. Cars still drive. Not seen in game yet.
- **0.6.6** They go home: at closing time the regulars, and some of the others, walk up the dead end alley and in at a door. In the morning they come out of it. Not seen in game yet.
- **0.6.5** The terrace table has another guest, because Lenny works the street now. Not seen in game yet.
- **0.6.4** The man who guards the table on the terrace has another face. Not seen in game yet.
- **0.6.3** Seven new Italian faces in Little Italy, in the place of others, so there are not more people. Not seen in game yet.
- **0.6.2** Fewer passers-by in Little Italy, about 15 less at the busiest hours and 12 less at night. The family, the regulars and the staff all stay, and nearly everybody else looks the part. Not seen in game yet.
- **0.6.1** The children and their family are never out after dark, also when the server and the game do not agree on the hour. Not seen in game yet.
- **0.6.0** More people run for cover when it rains, up to 400 ft away, and wait there in groups until it is dry. The first drops get a reaction, most hold their arms over their head as they run, and they shake the water off under the roof. Not seen in game yet.
- **0.5.4** Two path points had no height, so nobody came out at all.
- **0.5.3** People no longer walk into a wall: every walk starts at a point with nothing in between, and the terrace is joined to the street by its stairs. Dry places have room for a body. Not seen in game yet.
- **0.5.2** Nobody from the old map falls through Little Italy any more, and the list of people is sent much smaller. Five fewer guests on the terrace. The game no longer makes `a_m_m_stlat_02`. Not seen in game yet.
- **0.5.1** Five fewer guests at the restaurant on the square. Not seen in game yet.
- **0.5.0** Rain: people on a street look for a roof, put up an umbrella or go home. New role `shelter`. Not seen in game yet.
- **0.4.4** The restaurant on the square has guests and staff. Not seen in game yet.
- **0.4.3** A vendor in the food truck. New role `vendor`. Not seen in game yet.
- **0.4.2** The restaurant terrace has a boss at his own table, staff and guests of its own; clothes change. Not seen in game yet.
- **0.4.1** Little Italy: the restaurant terrace has guests by day and in the early evening. People in high heels are no longer left out. Not seen in game yet.
- **0.4.0** Streets: Little Italy has people. New roles `waiter`, `kid`, `mob` and `diner`. Not seen in game yet.
- **0.3.0** `Act`: use a machine now. Roles for customer service, cleaning and coffee. `Rest` can leave
  a broom in the hand for a walk. Not seen in game yet.
- **0.2.1** Everybody near each other does something different. Not seen in game yet.
- **0.2.0** People who behave like people: `Live`, `Rest` and `IsLiving`. Used first by `dps_trains`.
  Not seen in game yet.
- **0.1.0** First version: the gang list, the roster, the registry, pockets, alerts and the
  budget. Not seen in game yet.
