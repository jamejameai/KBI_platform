import test from 'node:test';
import assert from 'node:assert/strict';
import {
    DEFAULT_SIDEBAR_WIDTH,
    MIN_SIDEBAR_WIDTH,
    MAX_SIDEBAR_WIDTH,
    SIDEBAR_STEP,
    clampSidebarWidth,
    parseSidebarOpen,
    nextSidebarWidthForKey,
} from './sidebar.js';

test('sidebar width clamps cleanly within desktop bounds and falls back to default', () => {
    assert.equal(clampSidebarWidth(null), DEFAULT_SIDEBAR_WIDTH);
    assert.equal(clampSidebarWidth(''), DEFAULT_SIDEBAR_WIDTH);
    assert.equal(clampSidebarWidth('abc'), DEFAULT_SIDEBAR_WIDTH);
    assert.equal(clampSidebarWidth(120), MIN_SIDEBAR_WIDTH);
    assert.equal(clampSidebarWidth(500), MAX_SIDEBAR_WIDTH);
    assert.equal(clampSidebarWidth(280.4), 280);
});

test('stored sidebar open state defaults to open and honours closed flags', () => {
    assert.equal(parseSidebarOpen(null), true);
    assert.equal(parseSidebarOpen('1'), true);
    assert.equal(parseSidebarOpen('true'), true);
    assert.equal(parseSidebarOpen('0'), false);
    assert.equal(parseSidebarOpen('false'), false);
    assert.equal(parseSidebarOpen(false), false);
});

test('keyboard resize moves in fixed steps, jumps to bounds, and resets on Enter', () => {
    assert.equal(nextSidebarWidthForKey('ArrowRight', 264), 264 + SIDEBAR_STEP);
    assert.equal(nextSidebarWidthForKey('ArrowLeft', 264), 264 - SIDEBAR_STEP);
    assert.equal(nextSidebarWidthForKey('Home', 290), MIN_SIDEBAR_WIDTH);
    assert.equal(nextSidebarWidthForKey('End', 240), MAX_SIDEBAR_WIDTH);
    assert.equal(nextSidebarWidthForKey('Enter', 320), DEFAULT_SIDEBAR_WIDTH);
    assert.equal(nextSidebarWidthForKey('Escape', 264), null);
});
