import assert from 'node:assert/strict';
import { test } from 'node:test';
import { findJourneys, makeReport, readEntries, summarize } from './journeys.mjs';

const START = 1_800_000_000;
const DEADMINES = 799;

/** The file of the game, from lines such as "90 AT_DOOR P1", in seconds since the start. */
const makeFile = (lines) =>
    [
        'OMWDB = {',
        '["debug"] = {',
        '["entries"] = {',
        ...lines.map((line) => line.replace(/^\d+/, (seconds) => `"${START + Number(seconds)}`) + '",'),
        '},',
        '["isOn"] = true,',
        '},',
        '}',
    ].join('\n');

const find = (...lines) => findJourneys(readEntries(makeFile(lines)));

/** An entry of what is told, from the soonest and the latest, for somebody of level 45. */
const tell = (at, who, soonest, latest, activity = DEADMINES, model = 1) =>
    `${at} RANGE ${who} ${soonest} ${latest} 1 1 ${activity} 45 8 1436 ${model}`;

test('a journey goes from the first thing that was told to the door', () => {
    // Ten minutes. Told 5-15 all the time.
    const [journey, ...others] = find('0 LOGIN ME', '0 MOVING P1', tell(0, 'P1', 5, 15), '600 AT_DOOR P1');
    assert.equal(others.length, 0);
    assert.equal(journey.minutes, 10);
    assert.deepEqual(
        [journey.who, journey.activity, journey.level, journey.zone, journey.kind],
        ['P1', DEADMINES, 45, 1436, 'ground'],
    );
    // 20 readings, one each 30 seconds. With less than 5 minutes left it says too much: at 330, 360... 570.
    assert.deepEqual(journey.counts, {
        readings: 20,
        inside: 11,
        early: 9,
        late: 0,
        open: 0,
        untold: 0,
        insideWithoutRests: 11,
    });
});

test('a journey ends at the stone, where the group waits, and going from it to the door is not another one', () => {
    const journeys = find('0 MOVING P1', tell(0, 'P1', 5, 15), '600 AT_STONE P1', '700 MOVING P1', '800 AT_DOOR P1');
    assert.deepEqual(
        journeys.map(({ minutes }) => minutes),
        [10],
    );
});

test('who takes longer than the latest is late, and without a latest nobody is', () => {
    const [late] = find('0 MOVING P1', tell(0, 'P1', 0, 1), '120 AT_DOOR P1');
    assert.deepEqual([late.counts.late, late.counts.inside], [2, 2], 'late with 120 and 90 seconds left');
    const [open] = find('0 MOVING P1', tell(0, 'P1', 1, '-'), '120 AT_DOOR P1');
    assert.deepEqual([open.counts.open, open.counts.late, open.counts.early], [4, 0, 1]);
});

test('what was told changes on the way, and may be nothing for a while', () => {
    const [journey] = find(
        '0 FLYING P1',
        tell(0, 'P1', 1, 5),
        tell(60, 'P1', '-', '-'),
        tell(120, 'P1', 0, 1),
        '150 MOVING P1',
        '180 AT_DOOR P1',
    );
    assert.deepEqual([journey.counts.readings, journey.counts.untold, journey.counts.inside], [6, 2, 4]);
    assert.equal(journey.kind, 'flight');
});

test('a short rest is part of the journey, and a long one comes before it', () => {
    const [short] = find(
        '0 MOVING P1',
        tell(0, 'P1', 0, 3),
        '60 STOPPED P1',
        '120 OFFLINE P1',
        '180 MOVING P1',
        '300 AT_DOOR P1',
    );
    assert.deepEqual([short.minutes, short.restMinutes], [5, 2]);
    assert.equal(short.counts.inside, 6, 'with three minutes left or less, at 120, 150... 270');
    assert.equal(short.counts.insideWithoutRests, 10);
    const rest = ['60 STOPPED P1', '360 MOVING P1'];
    const [long] = find('0 MOVING P1', tell(0, 'P1', 0, 3), ...rest, '480 AT_DOOR P1');
    assert.deepEqual([long.minutes, long.restMinutes], [2, 0]);
});

test('who was there already, leaves, or goes to another dungeon has no journey', () => {
    assert.deepEqual(find('0 AT_DOOR P1', tell(1, 'P1', 0, 1), '300 MOVING P1', '900 AT_DOOR P1'), []);
    assert.deepEqual(find('0 MOVING P1', tell(0, 'P1', 5, 10), '30 AT_DOOR P1'), [], 'half a minute says nothing');
    assert.deepEqual(find('0 MOVING P1', tell(0, 'P1', 5, 10), '100 LEFT P1 1', '400 AT_DOOR P1'), []);
    assert.deepEqual(find('0 MOVING P1', tell(0, 'P1', 5, 10), '100 LOGIN ME', '400 AT_DOOR P1'), []);
    assert.deepEqual(find('0 MOVING P1', tell(0, 'P1', 5, 10), '100 DESTINATION ME 802', '400 AT_DOOR P1'), []);
    assert.equal(find('0 MOVING P1', tell(0, 'P1', 5, 10), '100 DESTINATION ME 799', '400 AT_DOOR P1').length, 1);
});

test('going out of the door for a moment is not another journey, but another dungeon is', () => {
    const journeys = find(
        '0 MOVING P1',
        tell(0, 'P1', 5, 10),
        '400 AT_DOOR P1',
        '500 MOVING P1',
        '700 AT_DOOR P1',
        '800 DESTINATION ME 802',
        '800 MOVING P1',
        tell(800, 'P1', 5, 10, 802),
        '1300 INSIDE P1',
    );
    assert.deepEqual(
        journeys.map(({ activity, minutes }) => [activity, Math.round(minutes)]),
        [
            [DEADMINES, 7],
            [802, 8],
        ],
    );
});

test('the time that the player saw nobody does not count, but a loading screen does', () => {
    const [journey] = find('0 MOVING P1', tell(0, 'P1', 5, 10), '60 BLIND ME', '600 SIGHT ME', '720 AT_DOOR P1');
    assert.equal(journey.minutes, 2);
    const [whole] = find('0 MOVING P1', tell(0, 'P1', 5, 10), '60 BLIND ME', '90 SIGHT ME', '720 AT_DOOR P1');
    assert.equal(whole.minutes, 12);
});

test('the player arrives by going into the dungeon, if it is the one of the group', () => {
    const [journey] = find(
        '0 MOVING ME',
        tell(0, 'ME', 5, 10),
        '100 ENTERED ME 34 false',
        '420 ENTERED ME 36 true',
    );
    assert.deepEqual([journey.who, journey.minutes], ['ME', 7]);
});

test('a teleport, a portal and a boat are told apart', () => {
    const getKind = (...lines) => find('0 MOVING ME', tell(0, 'ME', 5, 10), ...lines, '600 AT_DOOR ME')[0].kind;
    assert.equal(getKind('60 USED ME 18960', '62 JUMPED ME 1', '90 FLYING ME'), 'teleport');
    assert.equal(getKind('62 JUMPED ME 0'), 'portal or tram');
    assert.equal(getKind('60 ON_BOAT ME', '200 JUMPED ME 1'), 'boat', 'it goes to the other continent');
    const rest = ['60 STOPPED ME', '400 MOVING ME'];
    assert.equal(getKind('30 USED ME 8690', '32 JUMPED ME 0', ...rest), 'ground', 'it was before they left');
});

test('a line that is not an entry is left out', () => {
    const file = makeFile(['0 MOVING P1']) + '\n"Aldric Vey"\n"1800000000 omw 5 min"\n["x"] = "1800000000 MOVING P1",';
    assert.deepEqual(readEntries(file), [{ at: START, what: 'MOVING', who: 'P1', values: [''] }]);
});

test('each journey counts the same, however long it was', () => {
    // One is always inside for 2 minutes, and the other is late half of 40.
    const journeys = find(
        '0 MOVING P1',
        '0 MOVING P2',
        tell(0, 'P1', 0, 3),
        tell(0, 'P2', 0, 20),
        '120 AT_DOOR P1',
        '2400 AT_DOOR P2',
    );
    assert.deepEqual(summarize(journeys), {
        journeys: 2,
        inside: 75,
        early: 0,
        late: 25,
        open: 0,
        insideWithoutRests: 75,
    });
});

test('the report counts only what the newest way of calculating told', () => {
    assert.deepEqual(makeReport([]), ['Nobody arrived at a dungeon in this log.']);
    const lines = makeReport(
        find(
            '0 MOVING P1',
            '0 MOVING P2',
            tell(0, 'P1', 0, 1),
            tell(0, 'P2', 0, 3, DEADMINES, 2),
            '120 AT_DOOR P1',
            '120 AT_DOOR P2',
        ),
    );
    assert.equal(lines[0], 'Journeys told by the model 2: 1. By older ones, not counted: 1.');
    const all = lines.find((line) => line.startsWith('all of them'));
    assert.deepEqual(all.trim().split(/\s{2,}/), ['all of them', '1', '100%', '0%', '0%', '0%', '100%']);
});
