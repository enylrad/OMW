// Which zone a point of the world is in.

/** Continents where there are dungeons to travel to, by their number in the Map table. */
export const CONTINENTS = { EASTERN_KINGDOMS: 0, KALIMDOR: 1, ZEPHRAS_ISLE: 2991 };

const ZONE_MAP_TYPE = 3;
/** Their maps are drawn inside of the one of a zone, and they are lands of their own. */
const CITIES = ['Stormwind City', 'Ironforge', 'Darnassus', 'Orgrimmar', 'Thunder Bluff', 'Undercity'];

/** The zones of the game: the number of their map, their name, their continent and the rectangle it draws, in yards. */
export function readZones({ uiMaps, uiMapAssignments }) {
    const maps = new Map(uiMaps.map((row) => [row.ID, row]));
    return uiMapAssignments
        .filter((row) => Number(maps.get(row.UiMapID)?.Type) === ZONE_MAP_TYPE)
        .map((row) => ({
            id: Number(row.UiMapID),
            name: maps.get(row.UiMapID).Name_lang,
            continent: Number(row.MapID),
            south: Number(row.Region_0),
            east: Number(row.Region_1),
            north: Number(row.Region_3),
            west: Number(row.Region_4),
        }));
}

export function isInside(zone, { north, west, continent }) {
    const isBetween = (value, least, most) => value >= least && value <= most;
    return (
        zone.continent === continent &&
        isBetween(north, zone.south, zone.north) &&
        isBetween(west, zone.east, zone.west)
    );
}

/**
 * The zone of a flight master, called "Place, Zone" and sometimes with the zone cut short. The rectangles of the maps
 * overlap, so the name decides, except in a city, where the name is the one of the zone around it.
 */
export function findZoneByName(zones, name, point) {
    const candidates = zones.filter((zone) => isInside(zone, point));
    const city = candidates.find((zone) => CITIES.includes(zone.name));
    const zoneName = name.split(', ').at(-1);
    const zone = city ?? candidates.find((candidate) => candidate.name.startsWith(zoneName));
    if (!zone) {
        throw new Error(`${name} is in none of the zones it could be in: ${candidates.map(({ name }) => name)}`);
    }
    return zone;
}
