import assert from "node:assert/strict";
import { test } from "node:test";
import { buildHomes } from "./homes.mjs";

const zone = (id, name, south, north) => ({
    id,
    name,
    continent: 0,
    south,
    north,
    east: 0,
    west: 1000,
});
const ZONES = [zone(10, "Plain", 0, 1000), zone(20, "Hills", 900, 2000)];
const PLAIN = "1";
const HILLS = "2";

const area = (ID, AreaName_lang, ParentAreaID, ContinentID = "0") => ({
    ID,
    AreaName_lang,
    ParentAreaID,
    ContinentID,
});
const AREAS = [area(PLAIN, "Plain", "0"), area(HILLS, "Hills", "0")];

const town = (Name_lang, north, Flags = "5") => ({
    Name_lang,
    Flags,
    ContinentID: "0",
    Pos_0: String(north),
    Pos_1: "500",
});
const master = (name, north) => ({
    name,
    north,
    west: 400,
    continent: 0,
    lands: [10],
});

const build = (areas, towns, masters = []) =>
    buildHomes(
        { areas: [...AREAS, ...areas], pointsOfInterest: towns },
        masters,
        ZONES,
    );

test("a town is where the map marks it, in its zone", () => {
    assert.deepEqual(
        build([area("7", "Millbrook", HILLS)], [town("Millbrook", 950)]),
        [
            [
                7,
                {
                    name: "Millbrook",
                    land: 20,
                    north: 950,
                    west: 500,
                    owner: undefined,
                },
            ],
        ],
    );
});

test("a town with a flight master is where it is", () => {
    const homes = build(
        [area("7", "Millbrook", PLAIN)],
        [town("Millbrook", 300)],
        [master("Millbrook, Plain", 350)],
    );
    assert.deepEqual(homes, [
        [
            7,
            {
                name: "Millbrook",
                land: 10,
                north: 350,
                west: 400,
                owner: "Neutral",
            },
        ],
    ]);
});

test("the flight master of a city names it without saying that it is one", () => {
    const [[number]] = build(
        [area("9", "Stonewall City", "0")],
        [],
        [master("Stonewall, Plain", 350)],
    );
    assert.equal(number, 9);
});

test("a city without a flight master is in itself", () => {
    const [[number, { land }]] = build([], [town("Hills", 1500)]);
    assert.deepEqual([number, land], [Number(HILLS), 20]);
});

test("of two areas with the same name, it is the one of the zone where the town is", () => {
    const areas = [
        area("7", "Old Gate", PLAIN),
        area("8", "Old Gate", HILLS),
        area("9", "Old Gate", PLAIN, "5"),
    ];
    assert.deepEqual(
        build(areas, [town("Old Gate", 1500)]).map(([number]) => number),
        [8],
    );
});

test("what the map marks for a while, or is no town, is not one", () => {
    const areas = [area("7", "Watchtower", PLAIN), area("8", "Cave", PLAIN)];
    assert.deepEqual(
        build(areas, [town("Watchtower", 300, "135"), town("Cave", 300, "4")]),
        [],
    );
});

const getOwner = (areas, towns, masters) =>
    build(areas, towns, masters)[0][1].owner;
const masterOf = (faction, north) => ({
    ...master("Tower, Plain", north),
    faction,
});

test("a town is of whoever flies from there, and of both with the flight master of each one", () => {
    const areas = [area("7", "Millbrook", PLAIN)];
    const towns = [town("Millbrook", 300)];
    assert.equal(getOwner(areas, towns, [masterOf("Horde", 350)]), "Horde");
    assert.equal(
        getOwner(areas, towns, [
            masterOf("Horde", 350),
            masterOf("Alliance", 250),
        ]),
        "Neutral",
    );
    assert.equal(
        getOwner(areas, towns, [masterOf("Horde", 700)]),
        undefined,
        "too far to be its own",
    );
});

test("without a flight master a town is of whoever its zone is, unless its enemies live there", () => {
    const zoneOfAlliance = {
        ...area("3", "Plain", "0"),
        FactionGroupMask: "2",
    };
    assert.equal(
        getOwner(
            [zoneOfAlliance, area("7", "Millbrook", "3")],
            [town("Millbrook", 300)],
        ),
        "Alliance",
    );
    assert.equal(
        getOwner(
            [zoneOfAlliance, area("7", "Moonbrook", "3")],
            [town("Moonbrook", 300)],
        ),
        undefined,
    );
});

test("a city is of its own faction, and a whole zone of nobody", () => {
    const city = { ...area("9", "Stonewall City", "0"), FactionGroupMask: "4" };
    assert.equal(
        getOwner([city], [], [master("Stonewall, Plain", 350)]),
        "Horde",
    );
    assert.equal(getOwner([], [], [master("Plain, Plain", 350)]), undefined);
});
