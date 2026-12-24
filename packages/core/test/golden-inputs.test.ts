import assert from 'node:assert/strict';
import { test } from 'node:test';
import inputs from './golden/inputs.json' with { type: 'json' };
import { goldenInputs } from './scenarios.ts';

test('inputs.json, which the Swift tests read, matches scenarios.ts', () =>
  assert.deepEqual(JSON.parse(JSON.stringify(goldenInputs)), inputs));
