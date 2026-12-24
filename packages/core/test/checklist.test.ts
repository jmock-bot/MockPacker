import assert from 'node:assert/strict';
import { test } from 'node:test';
import { groupByCategory } from '../src/statuses.ts';
import { readinessScenarios } from './scenarios.ts';

test('categories follow checklist order, with unknown ones last', () => {
  const [base] = readinessScenarios.mixed.items;
  const items = ['Surf gear', 'Other', 'Shoes', 'Travel documents', 'Shoes'].map((category, i) => ({ ...base, id: String(i), category }));
  assert.deepEqual(
    groupByCategory(items).map((g) => [g.category, g.items.map((i) => i.id)]),
    [['Travel documents', ['3']], ['Shoes', ['2', '4']], ['Other', ['1']], ['Surf gear', ['0']]]
  );
});
