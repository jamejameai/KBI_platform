import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as m from './motion.js';

test('mouth shapes follow the letters', () => {
    assert.equal(m.visemeFor('a'), 'A');
    assert.equal(m.visemeFor('e'), 'E');
    assert.equal(m.visemeFor('o'), 'O');
    assert.equal(m.visemeFor('m'), 'M');
    assert.equal(m.visemeFor(' '), 'rest');
    assert.ok(['A', 'E', 'O', 'M'].includes(m.visemeFor('ក')));
});
test('JJ speaks English faster than Khmer', () => {
    assert.equal(m.charsPerSecond('hello'), 26);
    assert.equal(m.charsPerSecond('សួស្តី'), 17);
    assert.equal(m.isKhmer('Hi សួស្តី'), true);
    assert.equal(m.isKhmer('Hello'), false);
});
test('words keep their offsets and mark numbers', () => {
    const { words, length } = m.wordStarts('Only 3 left');
    assert.deepEqual(words.map((w) => w.start), [0, 5, 7]);
    assert.deepEqual(words.map((w) => w.isNumber), [false, true, false]);
    assert.equal(length, 11);
});
test('wordStarts handles Khmer', () => {
    const { words } = m.wordStarts('ថ្ងៃនេះ ហាងលក់បាន $190.75');
    assert.equal(words.length, 3);
    assert.equal(words[2].isNumber, true);
    assert.equal(words[1].text, 'ហាងលក់បាន');
    assert.equal(m.isNumberWord('៥០០០៛'), true);
    assert.equal(m.isNumberWord('ហាង'), false);
});
test('each answer is marked with the language most of it is written in', () => {
    assert.equal(m.answerLang('Only 3 left'), 'en');
    assert.equal(m.answerLang('ថ្ងៃនេះ ហាងលក់បាន $190.75'), 'km');
    assert.equal(m.answerLang('សួស្តី! I’m JJ — ជេជេ, your KBI AI. Ask me about the shop’s sales, stock or profit.'), 'en');
    assert.equal(m.answerLang('សួស្តី! ខ្ញុំជា ជេជេ (JJ) ជា AI របស់ KBI។'), 'km');
});
test('words are revealed as speech reaches them', () => {
    const { words } = m.wordStarts('Only 3 left');
    assert.equal(m.revealedCount(words, 0), 1);
    assert.equal(m.revealedCount(words, 6), 2);
    assert.equal(m.revealedCount(words, 99), 3);
});
test('thinking always shows for at least 450 ms', () => {
    assert.equal(m.MIN_THINK_MS, 450);
    assert.equal(m.SMILE_MS, 800);
    assert.equal(m.thinkRemaining(1000, 1200), 250);
    assert.equal(m.thinkRemaining(1000, 2000), 0);
});
