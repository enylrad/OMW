// Where the towns are, by the number of their area, for whoever has their hearthstone in one of them.
//
// The client does not say which ones have an inn, so every town is here. The point is the one of its flight master, and
// without one the middle of the town, as the map of the game marks it.
import { findLand, isInside } from './zones.mjs';

/** What the towns and the cities have in the table AreaPOI. Its other flags are of battles and events. */
const TOWN_FLAG = 1;
const EVENT_FLAGS = ~31;

const isTown = (row) => (row.Flags & TOWN_FLAG) !== 0 && (row.Flags & EVENT_FLAGS) === 0;

/** The areas that a town is: its flight master says "Stormwind", and the game "Stormwind City". */
function findAreas(areas, name, continent) {
    return areas.filter(
        (row) => [name, `${name} City`].includes(row.AreaName_lang) && Number(row.ContinentID) === continent,
    );
}

/** @returns {[number, { name: string, land: number, north: number, west: number }][]} in the order of their numbers */
export function buildHomes({ areas, pointsOfInterest }, flightMasters, zones, pieces = []) {
    const homes = new Map();
    const add = (area, name, land, { north, west }) => {
        if (!homes.has(Number(area.ID))) {
            homes.set(Number(area.ID), { name, land, north, west });
        }
    };
    for (const master of flightMasters) {
        const [name] = master.name.split(', ');
        findAreas(areas, name, master.continent).forEach((area) => add(area, name, master.lands[0], master));
    }
    const zoneNames = new Map(areas.map((row) => [row.ID, row.AreaName_lang]));
    for (const row of pointsOfInterest.filter(isTown)) {
        const point = { north: Number(row.Pos_0), west: Number(row.Pos_1), continent: Number(row.ContinentID) };
        for (const area of findAreas(areas, row.Name_lang, point.continent)) {
            const zoneName = zoneNames.get(area.ParentAreaID) ?? area.AreaName_lang; // a city is in no other
            const zone = zones.find((candidate) => candidate.name === zoneName && isInside(candidate, point));
            if (zone) {
                add(area, row.Name_lang, findLand(zone, pieces, point), point);
            }
        }
    }
    return [...homes].sort(([area], [other]) => area - other);
}
