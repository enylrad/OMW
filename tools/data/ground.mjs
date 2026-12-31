// What is done on foot: the passes between zones, and the doors of the dungeons.
import { findLand, findZoneByNameOnly, isInside } from './zones.mjs';

const DUNGEON_CATEGORY = 2;
/** Yards around a door where somebody is already waiting at it. */
const DOOR_RADIUS = 40;

/** The passes as places of two lands. */
export function buildPasses(manual, zones, pieces = []) {
    return manual.passes.list.map(({ zones: names, north, west, isShortcut }) => {
        const sides = names.map((name) => findZoneByNameOnly(zones, name));
        const point = { north, west, continent: sides[0].continent };
        const outside = sides.find((zone) => !isInside(zone, point));
        if (outside) {
            throw new Error(`The pass from ${names.join(' to ')} is not in the map of ${outside.name}`);
        }
        const lands = sides.map((zone) => findLand(zone, pieces, point));
        return { name: names.join(' - '), north, west, lands, ...(isShortcut && { isShortcut }) };
    });
}

/** The stone where the groups of a dungeon meet, or undefined if nobody marked it. */
function readStone({ stone }, zone, name) {
    const point = stone && { ...stone, continent: zone.continent };
    if (point && !isInside(zone, point)) {
        throw new Error(`The stone of ${name} is not in the map of ${zone.name}`);
    }
    return point;
}

/**
 * The doors of each dungeon, and its stone, by its number in the group finder. A dungeon without a known door is not
 * there.
 */
export function buildDoors({ maps, activities }, manual, zones, pieces = []) {
    const doors = new Map();
    for (const activity of activities.filter((row) => Number(row.GroupFinderCategoryID) === DUNGEON_CATEGORY)) {
        const id = Number(activity.ID);
        for (const entry of manual.doors.list) {
            if (entry.map !== Number(activity.MapID) || (entry.activities && !entry.activities.includes(id))) {
                continue;
            }
            const { Corpse_0, Corpse_1 } = maps.find((row) => row.ID === activity.MapID);
            const zone = findZoneByNameOnly(zones, entry.zone);
            const { north = Number(Corpse_0), west = Number(Corpse_1), radius = DOOR_RADIUS } = entry;
            const point = { north, west, continent: zone.continent };
            if (!isInside(zone, point)) {
                throw new Error(`The door of ${activity.FullName_lang} is not in the map of ${zone.name}`);
            }
            const door = {
                ...point,
                land: findLand(zone, pieces, point),
                radius: entry.isRough ? 0 : radius,
                isMeasured: entry.isMeasured ?? false,
            };
            const known = doors.get(id);
            doors.set(id, {
                name: activity.FullName_lang,
                doors: [...(known?.doors ?? []), door],
                stone: known?.stone ?? readStone(entry, zone, activity.FullName_lang),
            });
        }
    }
    return doors;
}
