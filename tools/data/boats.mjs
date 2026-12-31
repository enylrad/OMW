// Boats, zeppelins, and whatever else takes everybody from one place to another.
import { findLand, findZone, findZoneByNameOnly } from './zones.mjs';

/** Yards per second. */
const BOAT_SPEED = 30;
/** Seconds that a crossing takes over what is sailed at full speed, since a boat leaves and stops slowly. */
const SLOW_SECONDS = 8;
/** Seconds that a boat stays in a dock over what its route says. With both, the only boat that was timed fits. */
const EXTRA_STAY_SECONDS = 20;
const STOP_FLAG = 2;
const TELEPORT_FLAG = 1;
/** A route ends close to where it starts, or far, with a teleport back. Yards. */
const LONGEST_GAP = 1000;

function getSailedYards(from, to) {
    const isTeleport = (from.flags & TELEPORT_FLAG) !== 0 || from.continent !== to.continent;
    return isTeleport ? 0 : Math.hypot(from.x - to.x, from.y - to.y, from.z - to.z);
}

/** The stops of a route, each one with its place, how long it stays and the seconds of sailing to the next one. */
function readRoute(rows) {
    const points = rows
        .toSorted((a, b) => a.NodeIndex - b.NodeIndex)
        .map((row) => ({
            x: Number(row.Loc_0),
            y: Number(row.Loc_1),
            z: Number(row.Loc_2),
            continent: Number(row.ContinentID),
            flags: Number(row.Flags),
            stay: Number(row.Delay),
        }));
    const stops = [];
    let beforeFirstStop = 0;
    points.forEach((point, i) => {
        if (i > 0) {
            const yards = getSailedYards(points[i - 1], point);
            if (stops.length > 0) {
                stops.at(-1).yards += yards;
            } else {
                beforeFirstStop += yards;
            }
        }
        if (point.flags & STOP_FLAG) {
            stops.push({ north: point.x, west: point.y, continent: point.continent, stay: point.stay + EXTRA_STAY_SECONDS, yards: 0 });
        }
    });
    const gap = getSailedYards(points.at(-1), points[0]);
    stops.at(-1).yards += beforeFirstStop + (gap <= LONGEST_GAP ? gap : 0);
    return stops.map(({ yards, ...stop }) => ({ ...stop, sailing: yards / BOAT_SPEED + SLOW_SECONDS }));
}

/** A list of places where the same one, by name, is only once. Positions start at 1, as in Lua. */
function createPlaces(zones, pieces) {
    const places = [];
    const add = ({ name, zone, faction, stop }, { north, west, continent }) => {
        const found = places.findIndex((place) => place.name === name);
        if (found >= 0) {
            return found + 1;
        }
        const point = { north, west, continent };
        const lands = [findLand(findZone(zones, zone, point), pieces, point)];
        return places.push({ name, north, west, continent, lands, faction, stop });
    };
    return { places, add };
}

/** The docks as places, and the rides between them as links. The ends of a link are positions in places. */
export function buildRides({ taxiPathNodes }, manual, zones, pieces = []) {
    const { places, add } = createPlaces(zones, pieces);
    const links = new Map();
    const addLink = (from, to, seconds, wait) => {
        const key = `${from}>${to}`;
        if (from !== to && seconds < (links.get(key)?.seconds ?? Infinity)) {
            links.set(key, { from, to, seconds: Math.round(seconds), kind: 'RIDE', wait: Math.round(wait) });
        }
    };

    for (const { path, vehicle, stops: names } of manual.boats) {
        const stops = readRoute(taxiPathNodes.filter((row) => Number(row.PathID) === path));
        if (stops.length !== names.length) {
            throw new Error(`Path ${path} has ${stops.length} stops, and ${names.length} are named.`);
        }
        const docks = stops.map((stop, i) => add({ ...names[i], stop: vehicle }, stop));
        const cycle = stops.reduce((seconds, stop) => seconds + stop.sailing + stop.stay, 0);
        stops.forEach((_, start) => {
            let seconds = 0;
            for (let i = start; i < start + stops.length - 1; i++) {
                const [stop, next] = [i % stops.length, (i + 1) % stops.length];
                seconds += stops[stop].sailing;
                addLink(docks[start], docks[next], seconds, cycle);
                seconds += stops[next].stay; // for who stays on board
            }
        });
    }

    for (const { seconds, wait, ends } of manual.rides) {
        const [one, other] = ends.map((end) => {
            return add(end, { ...end, continent: findZoneByNameOnly(zones, end.zone).continent });
        });
        addLink(one, other, seconds, wait);
        addLink(other, one, seconds, wait);
    }
    return { places, links: [...links.values()] };
}
