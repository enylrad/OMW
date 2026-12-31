// Which zone a point of the world is in.

const ZONE_MAP_TYPE = 3;
/** No map of the game has a number as high as the ones of the pieces. */
const PIECE_NUMBERS = 100;
/** Their maps are drawn inside of the one of a zone, and they are lands of their own. */
const CITIES = ['Stormwind City', 'Ironforge', 'Darnassus', 'Orgrimmar', 'Thunder Bluff', 'Undercity'];

/** How many of the places of a zone are left under its level: one that is out of tune does not decide it. */
const LEVEL_SHARE = 0.1;

/**
 * The level from which people go to a zone, from the ones that the game gives to discover the places of it. Undefined
 * for a city, and for a zone whose places have none.
 */
function readLevel(areas, name, continent) {
    const zone = areas.find(
        (row) => row.AreaName_lang === name && row.ParentAreaID === '0' && Number(row.ContinentID) === continent,
    );
    const levels = areas
        .filter((row) => row.ParentAreaID === zone?.ID && Number(row.ExplorationLevel) > 0)
        .map((row) => Number(row.ExplorationLevel))
        .sort((level, other) => level - other);
    return levels[Math.floor(LEVEL_SHARE * (levels.length - 1))];
}

/**
 * The zones of the game: the number of their map, their name, their continent, the rectangle it draws, in yards, and
 * their level.
 */
export function readZones({ uiMaps, uiMapAssignments, areas = [] }, { levels } = {}) {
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
        }))
        .map((zone) => ({ ...zone, level: levels?.list[zone.name] ?? readLevel(areas, zone.name, zone.continent) }));
}

export function isInside(zone, { north, west, continent }) {
    const isBetween = (value, least, most) => value >= least && value <= most;
    return (
        zone.continent === continent &&
        isBetween(north, zone.south, zone.north) &&
        isBetween(west, zone.east, zone.west)
    );
}

/** The zone with a name that has a point in it. A name can be of two maps. */
export function findZone(zones, name, point) {
    const zone = zones.find((candidate) => candidate.name === name && isInside(candidate, point));
    if (!zone) {
        throw new Error(`There is no ${name} at ${point.north}, ${point.west}`);
    }
    return zone;
}

/** The zone with a name, wherever it is: for what is noted without its continent. */
export function findZoneByNameOnly(zones, name) {
    const zone = zones.find((candidate) => candidate.name === name);
    if (!zone) {
        throw new Error(`There is no zone called ${name}`);
    }
    return zone;
}

/** The parts of a zone that cannot be walked to from the rest, each one with a number of its own as its land. */
export function readPieces(manual, zones) {
    return manual.pieces.list.map(({ name, zone, north, south, west, east }, i) => {
        const { id, continent } = findZoneByNameOnly(zones, zone);
        return { name, land: id * PIECE_NUMBERS + i + 1, zone: id, continent, north, south, west, east };
    });
}

/** The land of a point: its zone, or the piece of it where it is. */
export function findLand(zone, pieces, point) {
    return pieces.find((piece) => piece.zone === zone.id && isInside(piece, point))?.land ?? zone.id;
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
