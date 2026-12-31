import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { convert, getNames, MEDIA_FOLDER, toBlp } from './blp.mjs';

const LARGEST_TGA = 64 * 1024; // a bigger one goes in the format of the game
const LARGEST_FOLDER = 400 * 1024;
const SIDE = 8;
const RED = [255, 0, 0];

test('the images in the format of the game are the ones of this folder', () => {
    const compressed = readdirSync(MEDIA_FOLDER).filter((file) => file.endsWith('.blp'));
    assert.deepEqual(compressed.sort(), getNames().map((name) => `${name}.blp`).sort());
    for (const name of getNames()) {
        const isTheSame = readFileSync(join(MEDIA_FOLDER, `${name}.blp`)).equals(convert(name));
        assert.ok(isTheSame, `${name} is old: run npm run art`);
    }
});

test('no image is bigger than it has to be', () => {
    const files = readdirSync(MEDIA_FOLDER).map((file) => ({ file, size: statSync(join(MEDIA_FOLDER, file)).size }));
    const large = files.filter(({ file, size }) => file.endsWith('.tga') && size > LARGEST_TGA);
    assert.deepEqual(large, []);
    const total = files.reduce((sum, { size }) => sum + size, 0);
    assert.ok(total <= LARGEST_FOLDER, `Media/ has ${total} bytes`);
});

test('an image is written with each smaller size, until one pixel', () => {
    const pixels = Float64Array.from({ length: SIDE * SIDE * 4 }, (_, i) => [...RED, 255][i % 4]);
    const file = toBlp({ width: SIDE, height: SIDE, pixels });
    assert.equal(file.toString('latin1', 0, 4), 'BLP2');
    assert.deepEqual([...file.subarray(8, 12)], [2, 8, 7, 1]);
    assert.deepEqual([file.readUInt32LE(12), file.readUInt32LE(16)], [8, 8]);
    assert.deepEqual([0, 1, 2, 3, 4].map((i) => file.readUInt32LE(20 + i * 4)), [1172, 1236, 1252, 1268, 0]);
    assert.deepEqual([0, 1, 2, 3, 4].map((i) => file.readUInt32LE(84 + i * 4)), [64, 16, 16, 16, 0]);
    assert.equal(file.length, 1284);
    const block = file.subarray(1172, 1188); // opaque, and red in the 16 bits of each of its two colors
    assert.deepEqual([block[0], block[1], block.readUInt16LE(8), block.readUInt16LE(10)], [255, 255, 0xf800, 0xf800]);
});
