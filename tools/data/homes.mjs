// Where the towns are, by the number of their area, for whoever has their hearthstone in one of them.
//
// The client does not say which ones have an inn, so every town is here. The point is the one of its flight master, and
// without one the middle of the town, as the map of the game marks it.
//
// The table of the areas says whose the cities are and whose some zones, but of the towns nothing. So a town is of
// whoever flies from there, and without a flight master of whoever its zone is.
import { findLand, isInside } from "./zones.mjs";

/** What the towns and the cities have in the table AreaPOI. Its other flags are of battles and events. */
const TOWN_FLAG = 1;
const EVENT_FLAGS = ~31;

const FACTION_MASKS = { Alliance: 2, Horde: 4 }; // the ones of FactionGroupMask
const FACTIONS = Object.keys(FACTION_MASKS);
const NEUTRAL = "Neutral";

/** How far from the middle of a town its flight master can be, in yards. The one of Theramore is the farthest. */
const MASTER_DISTANCE = 200;

/** Towns in a zone of one faction where its enemies live. */
const LOST_TOWNS = new Set(["Moonbrook"]);

/** The faction of a mask, or undefined when it is of nobody or of both. */
const getFaction = (mask) =>
    FACTIONS.find((faction) => Number(mask) === FACTION_MASKS[faction]);

/** Whose a town is: a faction, "Neutral", or undefined when nobody lives there who would let somebody in. */
function getOwner(area, zone, name, flightMasters, { north, west, continent }) {
    const near = flightMasters.filter(
        (master) =>
            master.continent === continent &&
            Math.hypot(master.north - north, master.west - west) <=
                MASTER_DISTANCE,
    );
    const owners = FACTIONS.filter((faction) =>
        near.some((master) => (master.faction ?? faction) === faction),
    );
    if (LOST_TOWNS.has(name)) {
        return undefined;
    }
    return (
        getFaction(area.FactionGroupMask) ??
        (owners.length > 1 ? NEUTRAL : owners[0]) ??
        getFaction(zone?.FactionGroupMask)
    );
}

const isTown = (row) =>
    (row.Flags & TOWN_FLAG) !== 0 && (row.Flags & EVENT_FLAGS) === 0;

/** The areas that a town is: its flight master says "Stormwind", and the game "Stormwind City". */
function findAreas(areas, name, continent) {
    return areas.filter(
        (row) =>
            [name, `${name} City`].includes(row.AreaName_lang) &&
            Number(row.ContinentID) === continent,
    );
}

/** @returns {[number, { name: string, land: number, north: number, west: number, owner?: string }][]} in the order of their numbers */
export function buildHomes(
    { areas, pointsOfInterest },
    flightMasters,
    zones,
    pieces = [],
) {
    const homes = new Map();
    const rows = new Map(areas.map((row) => [row.ID, row]));
    const add = (area, name, land, point) => {
        const zone = rows.get(area.ParentAreaID);
        const isWholeZone = !zone && !getFaction(area.FactionGroupMask); // such as Moonglade, which has its town apart
        if (!homes.has(Number(area.ID))) {
            const owner = isWholeZone
                ? undefined
                : getOwner(area, zone, name, flightMasters, point);
            homes.set(Number(area.ID), {
                name,
                land,
                north: point.north,
                west: point.west,
                owner,
            });
        }
    };
    for (const master of flightMasters) {
        const [name] = master.name.split(", ");
        findAreas(areas, name, master.continent).forEach((area) =>
            add(area, name, master.lands[0], master),
        );
    }
    for (const row of pointsOfInterest.filter(isTown)) {
        const point = {
            north: Number(row.Pos_0),
            west: Number(row.Pos_1),
            continent: Number(row.ContinentID),
        };
        for (const area of findAreas(areas, row.Name_lang, point.continent)) {
            const zoneName = (rows.get(area.ParentAreaID) ?? area)
                .AreaName_lang; // a city is in no other
            const zone = zones.find(
                (candidate) =>
                    candidate.name === zoneName && isInside(candidate, point),
            );
            if (zone) {
                add(area, row.Name_lang, findLand(zone, pieces, point), point);
            }
        }
    }
    return [...homes].sort(([area], [other]) => area - other);
}
