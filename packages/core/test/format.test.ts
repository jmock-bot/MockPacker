import assert from 'node:assert/strict';
import { afterEach, mock, test } from 'node:test';
import { addDays, dayLabel, daysUntil, eachDay, shortDate, todayIso } from '../src/format.ts';

const originalTz = process.env.TZ;
afterEach(() => {
  mock.timers.reset();
  if (originalTz === undefined) delete process.env.TZ;
  else process.env.TZ = originalTz;
});

/** Set the zone, then the clock to a local wall time in that zone. */
const at = (tz: string, localTime: string) => {
  process.env.TZ = tz;
  mock.timers.enable({ apis: ['Date'], now: new Date(localTime) });
};

const ZONES = ['Pacific/Kiritimati', 'Asia/Tokyo', 'Europe/London', 'UTC', 'America/Chicago', 'Pacific/Pago_Pago'];

for (const tz of ZONES) {
  test(`trip days keep their calendar dates in ${tz}`, () => {
    process.env.TZ = tz;
    assert.deepEqual(eachDay('2027-08-30', '2027-09-02'), ['2027-08-30', '2027-08-31', '2027-09-01', '2027-09-02']);
    assert.equal(shortDate('2027-08-14'), 'Aug 14, 2027');
    assert.equal(dayLabel('2027-08-14'), 'Saturday, Aug 14');
  });

  for (const time of ['00:00:01', '12:00:00', '23:59:59'])
    test(`countdown at ${time} in ${tz}`, () => {
      at(tz, `2027-08-14T${time}`);
      assert.equal(todayIso(), '2027-08-14');
      assert.equal(daysUntil('2027-08-14'), 0);
      assert.equal(daysUntil('2027-08-15'), 1);
      assert.equal(daysUntil('2027-08-13'), -1);
    });
}

test('daylight saving changes neither skip nor repeat a day', () => {
  process.env.TZ = 'America/New_York';
  assert.deepEqual(eachDay('2027-03-13', '2027-03-15'), ['2027-03-13', '2027-03-14', '2027-03-15']);
  assert.deepEqual(eachDay('2027-11-06', '2027-11-08'), ['2027-11-06', '2027-11-07', '2027-11-08']);
  at('America/New_York', '2027-03-13T12:00:00');
  assert.equal(daysUntil('2027-03-15'), 2);
});

test('trip day edge cases', () => {
  assert.equal(addDays('2027-12-31', 1), '2028-01-01');
  assert.equal(addDays('2027-03-01', -1), '2027-02-28');
  assert.deepEqual(eachDay('2028-02-28', '2028-03-01'), ['2028-02-28', '2028-02-29', '2028-03-01']);
  assert.deepEqual(eachDay('2027-08-14', '2027-08-14'), ['2027-08-14']);
  assert.deepEqual(eachDay('2027-08-15', '2027-08-14'), []);
  assert.equal(eachDay('2027-01-01', '2027-12-31').length, 60);
  assert.equal(daysUntil(null), null);
});
