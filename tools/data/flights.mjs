// The flight masters, and how long each flight takes.
import { findLand, findZoneByName } from './zones.mjs';

/** Yards per second. Thirteen direct flights timed in the game went between 29.9 and 30.2. */
const FLIGHT_SPEED = 30;
/**
 * A flight of several legs does not go down to the flight masters on its way: it goes from the path of one leg to the
 * one of the next. Yards that it may take between both. With 200, the five that were timed in the game are off by less
 * than 1 %, and adding up their legs was off by up to 13 %.
 */
const LONGEST_SHORTCUT = 200;

const FACTION_FLAGS = { 1: ['Alliance'], 2: ['Horde'], 3: ['Alliance', 'Horde'] };
const ALL_FACTION_FLAGS = 3;
/** The towers of the Eastern Plaguelands are only for who holds them. */
const TOWER_NODES = new Set([84, 85, 86, 87]);
/** The ones of Nighthaven take only a class, and only where their own leg goes. */
const CLASS_NODES = new Map([62, 63].map((id) => [id, 'DRUID']));

const getDistance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z);

/** Yards from the start of a path to each of its points. */
function measure(path) {
    const yards = [0];
    for (let i = 1; i < path.length; i++) {
        yards.push(yards[i - 1] + getDistance(path[i - 1], path[i]));
    }
    return yards;
}

/** One path after another, through the shortcut that makes both the shortest. */
export function joinPaths(first, second) {
    const [before, along] = [measure(first), measure(second)];
    let best = { yards: Infinity };
    first.forEach((leave, i) => {
        second.forEach((enter, j) => {
            const shortcut = getDistance(leave, enter);
            const yards = before[i] + shortcut + along.at(-1) - along[j];
            if (shortcut <= LONGEST_SHORTCUT && yards < best.yards) {
                best = { yards, i, j };
            }
        });
    });
    return [...first.slice(0, best.i + 1), ...second.slice(best.j)];
}

const getSeconds = (path) => Math.round(measure(path).at(-1) / FLIGHT_SPEED);

/** The shortest chain of legs from a node to each of the others, as lists of nodes. */
function findChains(start, nodes, legs) {
    const chains = new Map([[start, { yards: 0, nodes: [start] }]]);
    const left = new Set(nodes);
    while (left.size > 0) {
        const [nearest] = [...left].sort(
            (a, b) => (chains.get(a)?.yards ?? Infinity) - (chains.get(b)?.yards ?? Infinity),
        );
        left.delete(nearest);
        const chain = chains.get(nearest);
        for (const [to, path] of chain ? (legs.get(nearest) ?? []) : []) {
            const yards = chain.yards + measure(path).at(-1);
            if (left.has(to) && yards < (chains.get(to)?.yards ?? Infinity)) {
                chains.set(to, { yards, nodes: [...chain.nodes, to] });
            }
        }
    }
    return chains;
}

/** The legs between the flight masters, by where they start: { [from]: { [to]: path } }, as maps. */
function readLegs({ taxiPaths, taxiPathNodes }, factionsOf) {
    const points = Map.groupBy(taxiPathNodes, (row) => row.PathID);
    const legs = new Map();
    for (const row of taxiPaths) {
        const [from, to] = [Number(row.FromTaxiNode), Number(row.ToTaxiNode)];
        const isShared = factionsOf.get(from)?.some((faction) => factionsOf.get(to)?.includes(faction));
        if (isShared && points.has(row.ID)) {
            const path = points
                .get(row.ID)
                .sort((a, b) => a.NodeIndex - b.NodeIndex)
                .map((point) => ({ x: Number(point.Loc_0), y: Number(point.Loc_1), z: Number(point.Loc_2) }));
            legs.set(from, (legs.get(from) ?? new Map()).set(to, path));
        }
    }
    return legs;
}

/** The flight masters as places, and the flights between them as links. The ends of a link are positions in places. */
export function buildFlights(tables, zones, pieces = []) {
    const continents = new Set(zones.map((zone) => zone.continent));
    const nodes = tables.taxiNodes
        .map((row) => ({ ...row, id: Number(row.ID), factions: FACTION_FLAGS[row.Flags & ALL_FACTION_FLAGS] }))
        .filter((row) => row.factions && continents.has(Number(row.ContinentID)) && !TOWER_NODES.has(row.id));
    const factionsOf = new Map(nodes.map((node) => [node.id, node.factions]));
    const legs = readLegs(tables, factionsOf);
    const arrivals = new Set([...legs.values()].flatMap((byEnd) => [...byEnd.keys()]));

    const used = nodes.filter((node) => legs.has(node.id) || arrivals.has(node.id)).sort((a, b) => a.id - b.id);
    const positions = new Map(used.map((node, i) => [node.id, i + 1]));
    const places = used.map((node) => {
        const point = { north: Number(node.Pos_0), west: Number(node.Pos_1), continent: Number(node.ContinentID) };
        return {
            name: node.Name_lang,
            ...point,
            lands: [findLand(findZoneByName(zones, node.Name_lang, point), pieces, point)],
            faction: node.factions.length === 1 ? node.factions[0] : undefined,
            class: CLASS_NODES.get(node.id),
            stop: 'FLIGHT',
            taxiNode: node.id,
        };
    });

    const links = new Map();
    const addLink = (from, to, path, kind) => {
        const link = { from: positions.get(from), to: positions.get(to), seconds: getSeconds(path), kind };
        const key = `${from}>${to}`;
        if (link.seconds < (links.get(key)?.seconds ?? Infinity)) {
            links.set(key, link);
        }
    };
    for (const [from, byEnd] of legs) {
        byEnd.forEach((path, to) => addLink(from, to, path, 'FLIGHT'));
    }
    for (const faction of ['Alliance', 'Horde']) {
        const own = used.filter((node) => node.factions.includes(faction)).map((node) => node.id);
        for (const from of own.filter((id) => !CLASS_NODES.has(id))) {
            for (const [to, chain] of findChains(from, own, legs)) {
                if (to !== from && !legs.get(from)?.has(to)) {
                    const path = chain.nodes.slice(1).map((node, i) => legs.get(chain.nodes[i]).get(node));
                    addLink(from, to, path.reduce(joinPaths), 'LONG_FLIGHT');
                }
            }
        }
    }
    return { places, links: [...links.values()].sort((a, b) => a.from - b.from || a.to - b.to) };
}
