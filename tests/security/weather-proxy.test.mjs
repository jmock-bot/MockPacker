import test from 'node:test';
import assert from 'node:assert/strict';
import { makeWeatherHandler } from '../../netlify/functions/_weatherProxy.ts';

const origin = 'https://example.invalid/api/weather';
const valid = '?lat=29.7604&lon=-95.3698&start=2027-02-10&end=2027-02-16';
const allow = async () => ({ ok: true, userId: 'fixture' });
const reject = async () => ({ ok: false, status: 401, reason: 'no_token' });
const noFetch = async () => { assert.fail('Unexpected upstream request'); };

test('unauthenticated request is denied before any upstream call', async () => {
  const result = await makeWeatherHandler(reject, noFetch)(new Request(origin + valid));
  assert.equal(result.status, 401);
  assert.equal(result.headers.get('cache-control'), 'private, no-store');
});
test('method is limited to GET', async () => {
  const result = await makeWeatherHandler(allow, noFetch)(new Request(origin + valid, { method: 'POST' }));
  assert.equal(result.status, 405);
  assert.equal(result.headers.get('allow'), 'GET');
});
test('bad coordinates, missing fields, duplicate fields and dates are rejected', async () => {
  const handler = makeWeatherHandler(allow, noFetch);
  const queries = [
    '?lon=-95&start=2027-01-01&end=2027-01-03',
    valid.replace('29.7604',''),
    valid.replace('29.7604','91'),
    valid.replace('-95.3698','181'),
    valid.replace('29.7604','NaN'),
    valid.replace('2027-02-10','2027-02-30'),
    valid.replace('2027-02-16','2027-03-01'),
    valid.replace('2027-02-16','2027-02-09'),
    valid + '&lat=20',
    valid.replace('2027-02-10','0000-02-10'),
  ];
  for (const query of queries) assert.equal((await handler(new Request(origin + query))).status, 400, query);
});
test('valid authenticated query uses fixed provider host and no public cache', async () => {
  let called = 0;
  const handler = makeWeatherHandler(allow, async (url) => {
    called++;
    const parsed = new URL(url);
    assert.equal(parsed.origin, 'https://api.open-meteo.com');
    assert.equal(parsed.pathname, '/v1/forecast');
    assert.equal(parsed.searchParams.get('timezone'), 'auto');
    assert.equal(parsed.searchParams.get('latitude'), '29.7604');
    return Response.json({ daily: { time: ['2027-02-10'] } });
  });
  const result = await handler(new Request(origin + valid));
  assert.equal(result.status, 200);
  assert.equal(called, 1);
  assert.equal(result.headers.get('cache-control'), 'private, no-store');
  assert.equal(result.headers.get('x-content-type-options'), 'nosniff');
  assert.equal((await result.json()).ok, true);
});
test('upstream errors are generic and not public cached', async () => {
  const handler = makeWeatherHandler(allow, async () => new Response('secret provider detail', { status: 500 }));
  const result = await handler(new Request(origin + valid));
  assert.equal(result.status, 502);
  assert.equal((await result.json()).error, 'Weather provider error.');
  assert.equal(result.headers.get('cache-control'), 'private, no-store');
});
test('authentication exception fails closed without upstream call', async () => {
  const handler = makeWeatherHandler(async () => { throw Error('JWT detail'); }, noFetch);
  const result = await handler(new Request(origin + valid));
  assert.equal(result.status, 503);
  assert.equal((await result.json()).error, 'Authentication service unavailable.');
});
test('upstream timeout or exception fails closed', async () => {
  const handler = makeWeatherHandler(allow, async () => { throw Error('upstream private detail'); });
  const result = await handler(new Request(origin + valid));
  assert.equal(result.status, 504);
  assert.equal((await result.json()).error, 'Weather provider did not respond.');
});
