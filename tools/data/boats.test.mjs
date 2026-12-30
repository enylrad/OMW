import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildRides } from './boats.mjs';

const zone = (id, name, continent) => ({ id, name, continent, south: 0, east: 0, north: 10000, west: 10000 });
const ZONES = [zone(10, 'Coast', 0), zone(20, 'Island', 1), zone(30, 'Rock', 1)];
const [SAILING, TELEPORT, STOP] = [0, 1, 2];

/** A route from its points: [north, flags, continent]. Each stop is of 60 seconds there, and of 80 in the game. */
const makeRoute = (points) =>
    points.map(([north, flags, continent = 0], i) => ({
        PathID: '7',
        NodeIndex: String(i),
        Loc_0: String(north),
        Loc_1: '100',
        Loc_2: '0',
        ContinentID: String(continent),
        Flags: String(flags),
        Delay: flags === STOP ? '60' : '0',
    }));

const build = (points, stops, rides = []) =>
    buildRides({ taxiPathNodes: makeRoute(points) }, { boats: [{ path: 7, vehicle: 'BOAT', stops }], rides }, ZONES);

const describe = ({ places, links }) =>
    links.map(({ from, to, seconds, wait }) => {
        return `${places[from - 1].name} > ${places[to - 1].name} ${seconds} +${wait}`;
    });

const PORT = { name: 'Port', zone: 'Coast', faction: 'Horde' };
const BAY = { name: 'Bay', zone: 'Island' };
const PIER = { name: 'Pier', zone: 'Rock' };

test('a crossing is what is sailed at both sides of the teleport, and the longest wait is a whole turn', () => {
    // 600 + 900 yards one way, and 300 + 300 the other one: the way back starts before the first point.
    const coast = [[700, SAILING], [1000, STOP], [1600, TELEPORT]];
    const points = [...coast, [4100, SAILING, 1], [5000, STOP, 1], [5300, SAILING, 1]];
    // At 30 yards per second, and 8 more to leave and to stop: 50 + 8 and 20 + 8, and a turn of 86 + 160.
    assert.deepEqual(describe(build(points, [PORT, BAY])), ['Port > Bay 58 +246', 'Bay > Port 28 +246']);
});

test('with three stops, who goes to the last one stays on board', () => {
    const points = [[0, STOP], [3000, STOP], [6000, TELEPORT], [0, STOP, 1], [900, SAILING, 1]];
    const [turn, stay, first, second, last] = [494, 80, 108, 108, 38];
    assert.deepEqual(describe(build(points, [PORT, { ...PORT, name: 'Quay' }, BAY])), [
        `Port > Quay ${first} +${turn}`,
        `Port > Bay ${first + stay + second} +${turn}`,
        `Quay > Bay ${second} +${turn}`,
        `Quay > Port ${second + stay + last} +${turn}`,
        `Bay > Port ${last} +${turn}`,
        `Bay > Quay ${last + stay + first} +${turn}`,
    ]);
});

test('a dock where it stops twice is one place', () => {
    const points = [[0, STOP], [3000, STOP], [100, STOP]];
    const { places } = build(points, [PORT, { ...PORT, name: 'Quay' }, PORT]);
    assert.deepEqual(places.map((place) => place.name), ['Port', 'Quay']);
    assert.deepEqual(places.map((place) => place.stop), ['BOAT', 'BOAT']);
});

test('a ride is written by hand, and goes both ways', () => {
    const ends = [{ ...PORT, name: 'One', north: 5, west: 6 }, { ...PIER, name: 'Other', north: 7, west: 8 }];
    const manual = { boats: [], rides: [{ seconds: 60, wait: 70, ends }] };
    const { places, links } = buildRides({ taxiPathNodes: [] }, manual, ZONES);
    assert.deepEqual(describe({ places, links }), ['One > Other 60 +70', 'Other > One 60 +70']);
    assert.deepEqual(places.map(({ lands, faction }) => [lands, faction]), [[[10], 'Horde'], [[30], undefined]]);
});

test('a stop without a name, or in another zone, is an error', () => {
    assert.throws(() => build([[0, STOP], [3000, STOP]], [PORT]), /Path 7 has 2 stops, and 1 are named/);
    assert.throws(() => build([[0, STOP], [3000, STOP]], [PORT, BAY]), /There is no Island at 3000, 100/);
});
