import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildFlights, joinPaths } from './flights.mjs';
import { parseCsv } from './tables.mjs';
import { readZones } from './zones.mjs';

const [ALLIANCE, HORDE, BOTH, NOBODY] = [1025, 1026, 1027, 1024];
const [DRUID_NODE, TOWER_NODE] = [62, 84];

/** A made-up continent: a zone from 0 to 10000 in both directions, with a city in its first 1000 yards. */
const zones = readZones({
    uiMaps: [
        { ID: '10', Name_lang: 'Plain Fields', Type: '3' },
        { ID: '11', Name_lang: 'Ironforge', Type: '3' },
        { ID: '12', Name_lang: 'A continent', Type: '2' },
    ],
    uiMapAssignments: ['10', '11', '12'].map((UiMapID) => {
        const size = UiMapID === '11' ? '1000' : '10000';
        return { UiMapID, MapID: '0', Region_0: '0', Region_1: '0', Region_3: size, Region_4: size };
    }),
});

const node = (ID, name, north, Flags, ContinentID = '0') => ({
    ID: String(ID),
    Name_lang: name,
    Pos_0: String(north),
    Pos_1: '0',
    ContinentID,
    Flags: String(Flags),
});

/** Tables where each leg is { from, to, points }, and a point is [north, west]. The height is always the same. */
function makeTables(taxiNodes, legs) {
    return {
        taxiNodes,
        taxiPaths: legs.map(({ from, to }, i) => ({ ID: `${i}`, FromTaxiNode: `${from}`, ToTaxiNode: `${to}` })),
        taxiPathNodes: legs.flatMap(({ points }, i) =>
            points.map(([x, y], index) => ({
                PathID: `${i}`,
                NodeIndex: `${index}`,
                Loc_0: `${x}`,
                Loc_1: `${y}`,
                Loc_2: '50',
            })),
        ),
    };
}

const describe = ({ places, links }) =>
    links.map(({ from, to, seconds, kind }) => {
        const [start, end] = [places[from - 1].taxiNode, places[to - 1].taxiNode];
        return `${start} > ${end} ${seconds} ${kind}`;
    });

test('a flight lasts what its path measures, and only in the direction there is', () => {
    const nodes = [node(1, 'Here, Plain', 2000, ALLIANCE), node(2, 'There, Plain', 8000, ALLIANCE)];
    const tables = makeTables(nodes, [{ from: 1, to: 2, points: [[2000, 0], [5000, 4000], [8000, 0]] }]);
    assert.deepEqual(describe(buildFlights(tables, zones)), ['1 > 2 333 FLIGHT']);
});

test('a long flight takes the shortcut between its legs, and there is none where a leg goes there', () => {
    const nodes = [1, 2, 3].map((id) => node(id, 'Somewhere, Plain', id * 3000, HORDE));
    // Both legs go 900 yards to one side to land, or to take off, 100 yards from each other.
    const first = { from: 1, to: 2, points: [[3000, 0], [5950, 0], [5950, 900]] };
    const second = { from: 2, to: 3, points: [[6050, 900], [6050, 0], [9000, 0]] };
    const tables = makeTables(nodes, [first, second]);
    assert.deepEqual(describe(buildFlights(tables, zones)), [
        '1 > 2 128 FLIGHT',
        '1 > 3 200 LONG_FLIGHT',
        '2 > 3 128 FLIGHT',
    ]);
});

test('a flight goes by the flight master when the paths of both legs are too far from each other', () => {
    const point = (x, y) => ({ x, y, z: 0 });
    const goesBy = (gap) => {
        const master = point(gap / 2, 1000);
        const path = joinPaths([point(0, 0), point(0, 900), master], [master, point(gap, 900), point(gap, 0)]);
        return path.includes(master);
    };
    assert.deepEqual([goesBy(210), goesBy(190)], [true, false]);
});

test('nobody flies between the two factions, but both do from a node they share', () => {
    const nodes = [
        node(1, 'Keep, Plain', 1500, ALLIANCE),
        node(2, 'Camp, Plain', 3000, HORDE),
        node(3, 'Port, Plain', 4500, BOTH),
    ];
    const points = [[0, 0], [3000, 0]];
    const legs = [[1, 2], [1, 3], [3, 2]].map(([from, to]) => ({ from, to, points }));
    const { places, links } = buildFlights(makeTables(nodes, legs), zones);
    assert.deepEqual(describe({ places, links }), ['1 > 3 100 FLIGHT', '3 > 2 100 FLIGHT']);
    assert.deepEqual(places.map((place) => place.faction), ['Alliance', 'Horde', undefined]);
});

test('what is not a flight master for everybody is left out', () => {
    const nodes = [
        node(1, 'Keep, Plain', 1500, ALLIANCE),
        node(2, 'Transport, Boats', 3000, NOBODY),
        node(3, 'Battle, Somewhere', 4500, ALLIANCE, '30'),
        node(4, 'Alone, Plain', 4500, ALLIANCE),
        node(TOWER_NODE, 'Tower, Plain', 6000, ALLIANCE),
    ];
    const legs = [2, 3, TOWER_NODE].map((from) => ({ from, to: 1, points: [[0, 0], [3000, 0]] }));
    assert.deepEqual(buildFlights(makeTables(nodes, legs), zones), { places: [], links: [] });
});

test('the one of the druids is only for them, and flies only where its leg goes', () => {
    const nodes = [
        node(1, 'Keep, Plain', 1500, ALLIANCE),
        node(2, 'Port, Plain', 4500, ALLIANCE),
        node(DRUID_NODE, 'Nighthaven, Plain', 6000, ALLIANCE),
    ];
    const legs = [[DRUID_NODE, 1], [1, 2]].map(([from, to]) => ({ from, to, points: [[0, 0], [3000, 0]] }));
    const { places, links } = buildFlights(makeTables(nodes, legs), zones);
    assert.deepEqual(describe({ places, links }), ['1 > 2 100 FLIGHT', '62 > 1 100 FLIGHT']);
    assert.deepEqual(places.map((place) => place.class), [undefined, undefined, 'DRUID']);
});

test('a flight master in a city is in the city, and any other in the zone of its name', () => {
    const nodes = [node(1, 'Ironforge, Plain', 500, ALLIANCE), node(2, 'Keep, Plain', 1500, ALLIANCE)];
    const tables = makeTables(nodes, [{ from: 1, to: 2, points: [[500, 0], [1500, 0]] }]);
    assert.deepEqual(buildFlights(tables, zones).places.map((place) => place.lands), [[11], [10]]);
    nodes[1].Name_lang = 'Keep, Hills';
    assert.throws(() => buildFlights(tables, zones), /Keep, Hills is in none of the zones/);
});

test('a CSV may have commas, quotes and nothing in a field', () => {
    assert.deepEqual(parseCsv('Name,ID,Note\r\n"Lakeshire, Redridge",5,\n"A ""word""",6,x\n'), [
        { Name: 'Lakeshire, Redridge', ID: '5', Note: '' },
        { Name: 'A "word"', ID: '6', Note: 'x' },
    ]);
});
