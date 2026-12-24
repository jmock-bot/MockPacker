import assert from 'node:assert/strict';
import { mock, test } from 'node:test';
import { parseChatImport, splitChatLines } from '../src/chatImport.ts';
import { generatePackingList, recommendOutfit } from '../src/packing.ts';
import { computeReadiness } from '../src/readiness.ts';
import chatGolden from './golden/chatImport.json' with { type: 'json' };
import outfitGolden from './golden/outfits.json' with { type: 'json' };
import packingGolden from './golden/packing.json' with { type: 'json' };
import readinessGolden from './golden/readiness.json' with { type: 'json' };
import { chatScenarios, chatToday, outfitScenarios, packingScenarios, READINESS_NOW, readinessScenarios } from './scenarios.ts';

/** Compare as JSON, the way the golden files were written. */
function matches<A>(name: string, scenarios: Record<string, A>, golden: Record<string, unknown>, run: (a: A) => unknown) {
  test(`${name}: every scenario has a golden result`, () =>
    assert.deepEqual(Object.keys(scenarios).sort(), Object.keys(golden).sort()));
  for (const [key, input] of Object.entries(scenarios))
    test(`${name}: ${key}`, () => assert.deepEqual(JSON.parse(JSON.stringify(run(input))), golden[key]));
}

matches('packing list', packingScenarios, packingGolden, ([trip, activities, weather]) =>
  generatePackingList(trip, [...activities], [...weather]));

matches('outfit', outfitScenarios, outfitGolden, recommendOutfit);

matches('readiness', readinessScenarios, readinessGolden, (input) => {
  mock.timers.enable({ apis: ['Date'], now: new Date(READINESS_NOW) });
  try {
    return computeReadiness(input);
  } finally {
    mock.timers.reset();
  }
});

matches('chat import', chatScenarios, chatGolden, (text) => ({
  parsed: parseChatImport(text, chatToday()),
  lines: splitChatLines(text),
}));
