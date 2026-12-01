import { test } from 'node:test';
import assert from 'node:assert/strict';
import { authLinkTarget } from './links.js';

const paths = { login: '/login', register: '/register' };
const page = 'https://kbi.test/pricing';
const click = (over = {}) => ({ button: 0, metaKey: false, ctrlKey: false, shiftKey: false, altKey: false, defaultPrevented: false, ...over });
const link = (href, over = {}) => ({ href, target: '', download: false, optOut: false, ...over });

test('log-in and sign-up links open the pop-up', () => {
    assert.deepEqual(authLinkTarget(click(), link('https://kbi.test/login'), page, paths), { view: 'login', type: null, plan: null });
    assert.deepEqual(authLinkTarget(click(), link('/register'), page, paths), { view: 'register', type: null, plan: null });
    assert.deepEqual(authLinkTarget(click(), link('/register/'), page, paths), { view: 'register', type: null, plan: null });
});

test('sign-up links carry their business type and plan', () => {
    assert.deepEqual(authLinkTarget(click(), link('/register?type=salon&plan=starter'), page, paths),
        { view: 'register', type: 'salon', plan: 'starter' });
});

test('new-tab clicks, other sites and other pages are left alone', () => {
    for (const over of [{ metaKey: true }, { ctrlKey: true }, { shiftKey: true }, { altKey: true }, { button: 1 }, { defaultPrevented: true }]) {
        assert.equal(authLinkTarget(click(over), link('/login'), page, paths), null);
    }
    assert.equal(authLinkTarget(click(), link('/login', { target: '_blank' }), page, paths), null);
    assert.equal(authLinkTarget(click(), link('/login', { download: true }), page, paths), null);
    assert.equal(authLinkTarget(click(), link('/login', { optOut: true }), page, paths), null);
    assert.equal(authLinkTarget(click(), link('https://other.test/login'), page, paths), null);
    assert.equal(authLinkTarget(click(), link('/forgot-password'), page, paths), null);
    assert.equal(authLinkTarget(click(), link('/login-help'), page, paths), null);
    assert.equal(authLinkTarget(click(), null, page, paths), null);
});
