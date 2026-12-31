import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readZones } from './zones.mjs';

const area = (ID, AreaName_lang, ParentAreaID, ExplorationLevel, ContinentID = '0') => ({
    ID,
    AreaName_lang,
    ParentAreaID,
    ExplorationLevel: String(ExplorationLevel),
    ContinentID,
});
const assignment = (UiMapID, MapID = '0') => ({
    UiMapID,
    MapID,
    Region_0: '0',
    Region_1: '0',
    Region_3: '1000',
    Region_4: '1000',
});
const TABLES = {
    uiMaps: [
        { ID: '10', Name_lang: 'Plain', Type: '3' },
        { ID: '20', Name_lang: 'City', Type: '3' },
    ],
    uiMapAssignments: [assignment('10'), assignment('20')],
    areas: [
        area('1', 'Plain', '0', 0),
        area('2', 'City', '0', 10),
        ...[6, 24, 25, 27, 29, 24, 26, 28, 30, 31, 35].map((level, i) => area(String(100 + i), 'A place', '1', level)),
        area('200', 'A place without a level', '1', 0),
        area('3', 'Plain', '0', 0, '1'),
        area('300', 'A place of the other continent', '3', 60),
    ],
};

test('the level of a zone is a low one of its places, and not the lowest, which can be out of tune', () => {
    const [plain, city] = readZones(TABLES);
    assert.equal(plain.level, 24);
    assert.equal(city.level, undefined);
});

test('a level that is noted by hand wins', () => {
    assert.equal(readZones(TABLES, { levels: { list: { Plain: 47 } } })[0].level, 47);
});
