import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildDoors, buildPasses } from './ground.mjs';
import { findLand, readPieces } from './zones.mjs';

const zone = (id, name, south, north) => ({ id, name, continent: 0, south, north, east: 0, west: 1000 });
const ZONES = [zone(10, 'Plain', 0, 1000), zone(20, 'Hills', 900, 2000)];
const ISLAND = { name: 'Rock', zone: 'Plain', north: 300, south: 100, west: 300, east: 100 };

const readRock = () => readPieces({ pieces: { list: [ISLAND] } }, ZONES);

const pass = (north, west = 500) => ({ passes: { list: [{ zones: ['Plain', 'Hills'], north, west }] } });

test('a pass is a place of both zones', () => {
    const expected = { name: 'Plain - Hills', north: 950, west: 500, lands: [10, 20] };
    assert.deepEqual(buildPasses(pass(950), ZONES), [expected]);
});

test('a pass that not everybody takes is a shortcut', () => {
    const [shortcut] = buildPasses(
        { passes: { list: [{ zones: ['Plain', 'Hills'], north: 950, west: 500, isShortcut: true }] } },
        ZONES,
    );
    assert.equal(shortcut.isShortcut, true);
});

test('a pass out of the map of one of its zones is an error', () => {
    assert.throws(() => buildPasses(pass(500), ZONES), /The pass from Plain to Hills is not in the map of Hills/);
    assert.throws(() => buildPasses(pass(1500), ZONES), /is not in the map of Plain/);
});

test('an island of a zone is a land of its own', () => {
    const [rock] = readRock();
    const at = (north, west) => findLand(ZONES[0], [rock], { north, west, continent: 0 });
    assert.deepEqual([at(200, 200), at(200, 400), at(500, 200)], [rock.land, 10, 10]);
    assert.notEqual(rock.land, 10);
});

const DUNGEON = '2';
const activity = (ID, MapID, GroupFinderCategoryID = DUNGEON) => ({
    ID: String(ID),
    FullName_lang: `Dungeon ${ID}`,
    MapID: String(MapID),
    GroupFinderCategoryID,
});
const TABLES = {
    maps: [
        { ID: '36', Corpse_0: '400', Corpse_1: '500' },
        { ID: '40', Corpse_0: '0', Corpse_1: '0' },
    ],
    activities: [activity(1, 36), activity(2, 36), activity(3, 40), activity(4, 36, '114')],
};
const readDoors = (list) => [...buildDoors(TABLES, { doors: { list } }, ZONES)];

test('the door is where the client says, unless it was marked in the game', () => {
    const door = { north: 400, west: 500, continent: 0, land: 10, radius: 40, isMeasured: false };
    const [[id, { doors }]] = readDoors([{ map: 36, zone: 'Plain' }]);
    assert.deepEqual([id, doors], [1, [door]]);
    const [[, marked]] = readDoors([{ map: 36, zone: 'Plain', north: 410, west: 490, isMeasured: true }]);
    assert.deepEqual(marked.doors, [{ ...door, north: 410, west: 490, isMeasured: true }]);
});

test('a dungeon has the stone that was marked beside it, and each of its wings too', () => {
    const list = [{ map: 36, zone: 'Plain', stone: { north: 300, west: 450 } }, { map: 40, zone: 'Plain' }];
    const stone = { north: 300, west: 450, continent: 0 };
    assert.deepEqual(
        readDoors(list).map(([id, dungeon]) => [id, dungeon.stone]),
        [
            [1, stone],
            [2, stone],
            [3, undefined],
        ],
    );
    list[0].stone.north = 5000;
    assert.throws(() => readDoors(list), /The stone of Dungeon 1 is not in the map of Plain/);
});

test('a rough door tells nobody that they are at it', () => {
    const [[, { doors }]] = readDoors([{ map: 36, zone: 'Plain', radius: 80, isRough: true }]);
    assert.equal(doors[0].radius, 0);
});

test('each dungeon has its doors, and the ones without any are left out', () => {
    const list = [
        { map: 36, zone: 'Plain', activities: [2] },
        { map: 36, zone: 'Plain', activities: [2], north: 100, west: 100 },
    ];
    assert.deepEqual(readDoors(list).map(([id, { doors }]) => [id, doors.length]), [[2, 2]]);
    assert.throws(() => readDoors([{ map: 36, zone: 'Hills' }]), /The door of Dungeon 1 is not in the map of Hills/);
});
