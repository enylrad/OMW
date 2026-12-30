// Says how often the time that the addon told was right, from the debug log of somebody who played with it.
//
//   npm run journeys -- "<...>/WTF/Account/<account>/SavedVariables/OMW.lua"
//
// It compares what was told of each member with when they arrived. It reads the file, and prints no name: the log has
// none. How the log is written is in Core/Trace.lua.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const SECONDS_PER_MINUTE = 60;
const READING_SECONDS = 30; // how often what was told is compared with what was left
const SHORTEST_JOURNEY_SECONDS = 60; // of who was there already, or arrived while nobody saw it
const LONG_REST_SECONDS = 300; // after this, somebody had not left yet
const LONG_BLINDNESS_SECONDS = 60; // longer than a loading screen
const FAST_MOUNT_LEVEL = 60;
const MOUNT_LEVEL = 40;
const SHORT_MINUTES = 10;
const LONG_MINUTES = 20;

const ARRIVALS = new Set(['AT_DOOR', 'AT_STONE', 'INSIDE']); // groups wait at the stone, so who is there has arrived
const RESTS = new Set(['STOPPED', 'DEAD', 'OFFLINE', 'ELSEWHERE']);
const FLIGHTS = new Set(['FLYING']);
const BOATS = new Set(['ON_BOAT', 'ON_ZEPPELIN']);
const LEAPS = new Set(['USED', 'JUMPED']); // a hearthstone or a teleport of their own, and being somewhere else at once
const STATES = new Set([
    ...ARRIVALS,
    ...RESTS,
    ...FLIGHTS,
    ...BOATS,
    'MAYBE_INSIDE',
    'NO_DATA',
    'MOVING',
    'ON_THE_WAY',
    'AT_DOCK',
    'AT_ZEPPELIN',
    'AT_FLIGHT_MASTER',
    'TELEPORTING',
    'NO_STATE',
]);

const toNumber = (value) => (value === undefined || value === '-' ? null : Number(value));

/** The entries of the log in a file of saved variables: { at, what, who, values }. */
export function readEntries(text) {
    return [...text.matchAll(/^\s*"(\d{9,11}) ([A-Z_]+) (ME|P\d+|-)((?: [^"\s]+)*)"/gm)].map(
        ([, at, what, who, values]) => ({ at: Number(at), what, who, values: values.trim().split(' ') }),
    );
}

/** What was told at a moment, or undefined if it was nothing yet. */
const tellingAt = (tellings, at) => tellings.findLast((telling) => telling.at <= at);

/** When somebody rested: { from, to }, one after another. */
function findRests(states, end) {
    const rests = [];
    states.forEach(({ at, state }, i) => {
        if (RESTS.has(state)) {
            const last = rests.at(-1);
            const to = states[i + 1]?.at ?? end;
            if (last?.to === at) {
                last.to = to;
            } else {
                rests.push({ from: at, to });
            }
        }
    });
    return rests;
}

/** "early" for who arrived before the soonest that was told, "late" for after the latest, or "inside". */
function compare({ soonest, latest }, seconds) {
    const minutes = seconds / SECONDS_PER_MINUTE;
    if (minutes < soonest) {
        return 'early';
    }
    return latest !== null && minutes > latest ? 'late' : 'inside';
}

function makeJourney({ who, tellings, states, leaps }, end) {
    const rests = findRests(states, end);
    const lastLongRest = rests.findLast((rest) => rest.to - rest.from >= LONG_REST_SECONDS);
    const start = Math.max(tellings[0].at, lastLongRest?.to ?? 0);
    if (end - start < SHORTEST_JOURNEY_SECONDS) {
        return null;
    }
    const restedSince = (from) =>
        rests.reduce((sum, rest) => sum + Math.max(0, rest.to - Math.max(rest.from, from)), 0);
    const counts = { readings: 0, inside: 0, early: 0, late: 0, open: 0, untold: 0, insideWithoutRests: 0 };
    for (let at = start; at < end; at += READING_SECONDS) {
        const telling = tellingAt(tellings, at);
        counts.readings += 1;
        if (telling.soonest === null) {
            counts.untold += 1;
        } else {
            counts[compare(telling, end - at)] += 1;
            counts.insideWithoutRests += compare(telling, end - at - restedSince(at)) === 'inside' ? 1 : 0;
            counts.open += telling.latest === null ? 1 : 0;
        }
    }
    const { activity, level, classNumber, model } = tellings.at(-1);
    const { zone, soonest, latest } = tellingAt(tellings, start);
    const wasIn = (kinds) => states.some(({ at, state }, i) => kinds.has(state) && (states[i + 1]?.at ?? end) > start);
    const hasLeapt = (kind) => leaps.some(({ at, what }) => what === kind && at >= start);
    const getKind = () => {
        if (hasLeapt('USED')) {
            return 'teleport';
        } else if (wasIn(BOATS)) {
            return 'boat';
        } else if (hasLeapt('JUMPED')) {
            return 'portal or tram';
        }
        return wasIn(FLIGHTS) ? 'flight' : 'ground';
    };
    return {
        who,
        activity,
        level,
        classNumber,
        model,
        zone,
        told: { soonest, latest },
        minutes: (end - start) / SECONDS_PER_MINUTE,
        restMinutes: restedSince(start) / SECONDS_PER_MINUTE,
        kind: getKind(),
        counts,
    };
}

/** The journeys that ended at the dungeon of the group while the player saw it. */
export function findJourneys(entries) {
    const journeys = [];
    let travelers = new Map();
    let blindSince = null;

    const find = (who) => {
        if (!travelers.has(who)) {
            travelers.set(who, { who, tellings: [], states: [], leaps: [], arrivedAt: null });
        }
        return travelers.get(who);
    };
    const arrive = (traveler, at) => {
        const activity = traveler.tellings.at(-1)?.activity;
        if (activity === undefined || traveler.arrivedAt === activity) {
            return; // nothing was told, or they went out for a moment
        }
        const journey = makeJourney(traveler, at);
        if (journey) {
            journeys.push(journey);
        }
        traveler.arrivedAt = activity;
    };
    const startAgain = (traveler, at) => {
        traveler.tellings = traveler.tellings.slice(-1).map((telling) => ({ ...telling, at }));
        traveler.states = traveler.states.slice(-1).map((state) => ({ ...state, at }));
    };
    const tell = (traveler, at, values) => {
        const [soonest, latest, , , activity, level, classNumber, zone, model] = values.map(toNumber);
        if (traveler.tellings.at(-1)?.activity !== activity) {
            traveler.tellings = [];
        }
        traveler.tellings.push({ at, soonest, latest, activity, level, classNumber, zone, model });
        if (ARRIVALS.has(traveler.states.at(-1)?.state)) {
            traveler.arrivedAt = activity; // they were there before anything was told
        }
    };

    for (const { at, what, who, values } of entries) {
        if (what === 'LOGIN' || what === 'ON') {
            travelers = new Map(); // the numbers of the players start again, or nobody was looking
            blindSince = null;
        } else if (what === 'LEFT' || what === 'JOINED') {
            travelers.delete(who);
        } else if (what === 'DESTINATION') {
            for (const traveler of travelers.values()) {
                const isSame = traveler.tellings.at(-1)?.activity === toNumber(values[0]);
                traveler.tellings = isSame ? traveler.tellings : [];
                traveler.arrivedAt = isSame ? traveler.arrivedAt : null;
            }
        } else if (what === 'BLIND') {
            blindSince = at;
        } else if (what === 'SIGHT') {
            if (blindSince !== null && at - blindSince >= LONG_BLINDNESS_SECONDS) {
                travelers.forEach((traveler) => startAgain(traveler, at));
            }
            blindSince = null;
        } else if (what === 'RANGE') {
            tell(find(who), at, values);
        } else if (LEAPS.has(what)) {
            find(who).leaps.push({ at, what });
        } else if (what === 'ENTERED' && values[1] === 'true') {
            arrive(find(who), at);
        } else if (STATES.has(what)) {
            const traveler = find(who);
            traveler.states.push({ at, state: what });
            if (ARRIVALS.has(what)) {
                arrive(traveler, at);
            }
        }
    }
    return journeys;
}

/** The shares of some journeys, in percent. Each journey counts the same, however long it was. */
export function summarize(journeys) {
    const share = (name) => {
        const told = journeys.map(({ counts }) => ({ counts, total: counts.readings - counts.untold }));
        const withTelling = told.filter(({ total }) => total > 0);
        const sum = withTelling.reduce((total, { counts, total: readings }) => total + counts[name] / readings, 0);
        return withTelling.length > 0 ? Math.round((100 * sum) / withTelling.length) : null;
    };
    return {
        journeys: journeys.length,
        inside: share('inside'),
        early: share('early'),
        late: share('late'),
        open: share('open'),
        insideWithoutRests: share('insideWithoutRests'),
    };
}

function getLevelBand({ level }) {
    if (level === null) {
        return 'level unknown';
    } else if (level >= FAST_MOUNT_LEVEL) {
        return 'level 60';
    }
    return level >= MOUNT_LEVEL ? 'level 40 to 59' : 'level below 40';
}

function getLength({ minutes }) {
    if (minutes < SHORT_MINUTES) {
        return 'under 10 minutes';
    }
    return minutes < LONG_MINUTES ? '10 to 20 minutes' : 'over 20 minutes';
}

// What is printed of each group, and how it is called.
const SHARES = [
    ['inside', 'inside'],
    ['early', 'early'],
    ['late', 'late'],
    ['open', 'no latest'],
    ['insideWithoutRests', 'no rests'],
];
const NAME_WIDTH = 20;
const CELL_WIDTH = 11;

const GROUPINGS = [
    () => 'all of them',
    ({ who }) => (who === 'ME' ? 'the player' : 'the others'),
    getLevelBand,
    ({ kind }) => `by ${kind}`,
    getLength,
];

/** The table that is printed, line by line. */
export function makeReport(journeys) {
    if (journeys.length === 0) {
        return ['Nobody arrived at a dungeon in this log.'];
    }
    const model = Math.max(...journeys.map((journey) => journey.model));
    const current = journeys.filter((journey) => journey.model === model);
    const old = journeys.length - current.length;
    const lines = [`Journeys told by the model ${model}: ${current.length}. By older ones, not counted: ${old}.`, ''];
    const toLine = (name, cells) => name.padEnd(NAME_WIDTH) + cells.map((cell) => cell.padStart(CELL_WIDTH)).join('');
    lines.push(toLine('', ['journeys', ...SHARES.map(([, title]) => title)]));
    for (const group of GROUPINGS) {
        for (const [name, members] of Map.groupBy(current, group)) {
            const summary = summarize(members);
            const shares = SHARES.map(([share]) => (summary[share] === null ? '-' : `${summary[share]}%`));
            lines.push(toLine(name, [String(summary.journeys), ...shares]));
        }
    }
    return [
        ...lines,
        '',
        'inside     they needed what was told. Without a latest, only being early is wrong',
        'early      they needed less than the soonest',
        'late       they needed more than the latest',
        'no latest  only the soonest was told, as in "10+ min"',
        'no rests   the share inside without the time that they were stopped, dead, offline or going elsewhere',
    ];
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
    const file = process.argv[2];
    if (!file) {
        console.error('Say which file: npm run journeys -- "<path to SavedVariables/OMW.lua>"');
        process.exitCode = 1;
    } else {
        makeReport(findJourneys(readEntries(readFileSync(file, 'utf8')))).forEach((line) => console.log(line));
    }
}
