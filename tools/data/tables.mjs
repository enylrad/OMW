// The tables of the game client that the travel data comes from, as wago.tools gives them.
//
// They stay out of the repository: each one is downloaded once into tools/data/tables, which Git ignores.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

/** The client of WoW: Forever that everything is generated from. */
export const BUILD = '1.60.1.71619';

const folder = join(import.meta.dirname, 'tables', BUILD);

/** Reads a CSV with a header into one object per row. A text between quotes may have commas and double quotes in it. */
export function parseCsv(text) {
    const lines = text.split(/\r?\n/).filter((line) => line !== '');
    const [header, ...rows] = lines.map((line) =>
        [...line.matchAll(/(?:^|,)(?:"((?:[^"]|"")*)"|([^,]*))/g)].map(
            ([, quoted, plain]) => quoted?.replaceAll('""', '"') ?? plain,
        ),
    );
    return rows.map((row) => Object.fromEntries(header.map((name, i) => [name, row[i]])));
}

/** The rows of a table, such as TaxiNodes. */
export async function loadTable(name) {
    const file = join(folder, `${name}.csv`);
    if (!existsSync(file)) {
        const response = await fetch(`https://wago.tools/db2/${name}/csv?build=${BUILD}`);
        if (!response.ok) {
            throw new Error(`${name} could not be downloaded: ${response.status}`);
        }
        mkdirSync(folder, { recursive: true });
        writeFileSync(file, await response.text());
    }
    return parseCsv(readFileSync(file, 'utf8'));
}
