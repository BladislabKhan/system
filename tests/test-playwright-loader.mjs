import assert from 'node:assert/strict';
import { launchChromium } from '../integrations/profile-overrides/skills/codex-home/web-clone/scripts/lib/playwright-loader.mjs';
let calls = 0;
const result = await launchChromium({ launch: async options => {
  calls++;
  assert.deepEqual(options, { headless: true });
  return 'isolated-browser';
} });
assert.equal(result, 'isolated-browser');
const expected = new Error('missing browser');
await assert.rejects(launchChromium({ launch: async () => { calls++; throw expected; } }), error => error === expected);
assert.equal(calls, 2, 'Do not fall back to a user Chrome installation.');
console.log('Headless-only browser launcher and no Chrome fallback PASS');
