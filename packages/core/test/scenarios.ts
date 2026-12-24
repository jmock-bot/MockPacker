/**
 * Inputs behind test/golden/*.json. The golden files were recorded from the
 * web app's own code (main @ c2aaed3) before it moved into this package, so
 * they pin "same input, same output" across the move.
 */
import type {
  Activity, Outfit, PackingItem, Shipment, Theme, Trip, TripKind, TripMember, WeatherDay,
} from '../src/types.ts';

export const day = (date: string, tMin: number | null, tMax: number | null, precipProb = 0, windMax = 5): WeatherDay => ({
  date, tMin, tMax, precipProb, windMax, code: 0,
});

const facts = {
  trip_type: 'personal' as TripKind, transport: null as string | null, lodging_type: 'hotel' as string | null,
  country: 'United States', laundry_available: false, days: 4, international: false,
};
const act = (kind: string, dress_code: string | null = null) => ({ kind, dress_code, intensity: 'low', setting: 'mixed' });

export const packingScenarios = {
  weekendByCar: [{ ...facts, transport: 'car', days: 2 }, [], []],
  businessFlightCold: [{ ...facts, trip_type: 'business', transport: 'flight', days: 3 }, [act('conference', 'business')], [day('2027-01-10', 30, 41)]],
  internationalTwoWeeks: [{ ...facts, transport: 'flight', country: 'Portugal', international: true, days: 14 }, [act('sightseeing'), act('hiking')], [day('2027-05-01', 55, 80, 40)]],
  familyBeachWithLaundry: [{ ...facts, trip_type: 'family', transport: 'car', lodging_type: 'rental', laundry_available: true, days: 9 }, [act('beach'), act('pool'), act('formal_dinner', 'formal')], [day('2027-07-01', 74, 91, 20)]],
  campingSki: [{ ...facts, lodging_type: 'campground', days: 5 }, [act('camping'), act('skiing'), act('golf'), act('photography'), act('concert'), act('exercise')], [day('2027-02-01', 12, 28, 60)]],
  cruise: [{ ...facts, transport: 'cruise', lodging_type: 'cruise', days: 7 }, [act('cruise_day')], []],
  zeroDays: [{ ...facts, days: 0 }, [], [day('2027-02-01', null, null)]],
} as const;

const fullActivity = (over: Partial<Activity>): Activity => ({
  id: 'a', trip_id: 't', name: 'A', kind: 'custom', date: null, start_time: null, end_time: null, location: null,
  dress_code: null, setting: 'indoor', intensity: 'low', equipment: null, notes: null, ...over,
});
const theme = (over: Partial<Theme>): Theme => ({
  id: 'th', trip_id: 't', name: 'All-White', date: '2027-08-18', description: null, colors: 'white, cream', dress_code: 'Resort wear',
  suggested_clothing: null, required_accessories: 'Tan sandals', status: 'approved', created_by: null, ...over,
});
const outfit = (over: Partial<Outfit>): Outfit => ({
  id: 'o', trip_id: 't', member_id: 'm1', date: '2027-08-18', title: 'Linen', top_item: 'White shirt', bottom_item: 'Chinos', shoes: 'Sandals',
  outerwear: null, accessories: null, notes: null, product_links: null, photo_path: null, external_image_url: null, chosen: true, approved: false, created_by: null, ...over,
});

export const outfitScenarios = {
  plain: { day: '2027-08-14', weather: undefined, activities: [], theme: undefined, otherOutfits: [] },
  themed: { day: '2027-08-18', weather: day('2027-08-18', 70, 88, 45, 25), activities: [fullActivity({ kind: 'photography', setting: 'outdoor' })], theme: theme({}), otherOutfits: [outfit({})] },
  formal: { day: '2027-08-17', weather: day('2027-08-17', 50, 65), activities: [fullActivity({ kind: 'formal_dinner', dress_code: 'formal' })], theme: undefined, otherOutfits: [] },
  business: { day: '2027-08-17', weather: undefined, activities: [fullActivity({ kind: 'business', dress_code: 'Business' })], theme: undefined, otherOutfits: [] },
  beach: { day: '2027-08-15', weather: day('2027-08-15', 75, 92), activities: [fullActivity({ kind: 'beach', setting: 'outdoor' })], theme: undefined, otherOutfits: [] },
  activeSightseeing: { day: '2027-08-16', weather: day('2027-08-16', 60, 70), activities: [fullActivity({ kind: 'sightseeing', setting: 'outdoor', intensity: 'high' })], theme: undefined, otherOutfits: [] },
};

/** Noon, 12 calendar days before the sample trip starts. */
export const READINESS_NOW = '2027-08-02T12:00:00';

const trip: Trip = {
  id: 't', owner_id: 'u', name: 'Beach Week', trip_type: 'group', city: 'Hilton Head', region: 'SC', country: 'United States', lodging_type: 'rental',
  lodging_name: null, address: null, depart_location: null, transport: 'car', start_date: '2027-08-14', end_date: '2027-08-18', travelers_count: 2,
  laundry_available: true, lat: null, lon: null, notes: null, is_demo: true, created_at: '2027-07-01T00:00:00Z',
};
const member = (id: string, role: TripMember['role']): TripMember => ({
  id, trip_id: 't', user_id: null, name: id, email: null, role, color: '#0e7490', invite_code: null, joined: true,
});
const item = (id: string, over: Partial<PackingItem>): PackingItem => ({
  id, trip_id: 't', member_id: 'm1', name: id, category: 'Clothing', qty: 1, required: true, packed: false, status: 'own', day: null, activity_id: null,
  last_minute: false, notes: null, photo_path: null, external_image_url: null, product_url: null, store: null, est_price: null, created_by: null, created_at: '2027-07-01T00:00:00Z', ...over,
});
const shipment = (id: string, over: Partial<Shipment>): Shipment => ({
  id, trip_id: 't', member_id: null, packing_item_id: null, carrier: 'ups', tracking_number: null, tracking_url: null, retailer: null, order_number: null,
  status: 'in_transit', eta_date: null, last_scan: null, last_scan_at: null, created_at: '2027-07-01T00:00:00Z', ...over,
});
const members = [member('m1', 'owner'), member('m2', 'traveler'), member('m3', 'viewer')];
const items = [
  item('id-card', { category: 'Travel documents', packed: true }),
  item('confirmation', { category: 'Travel documents', member_id: null }),
  item('shirts', { packed: true }),
  item('sunscreen', { status: 'need', member_id: 'm2', required: false }),
  item('dress', { status: 'ordered', member_id: 'm2', activity_id: 'dinner' }),
  item('sandals', { status: 'delivered', member_id: 'm2', packed: true, activity_id: 'dinner' }),
];

export const readinessScenarios = {
  empty: { trip, items: [], shipments: [], outfits: [], themes: [], activities: [], members: [] },
  mixed: {
    trip, items, members,
    shipments: [
      shipment('delivered', { status: 'delivered', packing_item_id: 'sandals' }),
      shipment('delayed', { status: 'delayed', retailer: 'Nordstrom', eta_date: '2027-08-13' }),
      shipment('exception', { status: 'exception' }),
      shipment('late', { eta_date: '2027-08-14' }),
      shipment('close', { eta_date: '2027-08-12' }),
      shipment('fine', { eta_date: '2027-08-08' }),
    ],
    outfits: [outfit({}), outfit({ id: 'o2', member_id: 'm2', chosen: false })],
    themes: [theme({})],
    activities: [fullActivity({ id: 'dinner', kind: 'formal_dinner', date: '2027-08-17', dress_code: 'formal' })],
  },
  everythingPacked: { trip, items: items.map((i) => ({ ...i, packed: true, status: 'own' as const })), shipments: [], outfits: [], themes: [], activities: [], members },
};

/** Fixed "today" for chat imports: July 1, 2027, local time. */
export const chatToday = () => new Date(2027, 6, 1, 12);
export const chatScenarios = {
  dateRange: 'Maya: ok so are we doing Lisbon Aug 14–20??\nJon: yes!! I already found a flight\nPriya: I want to do the day trip to Sintra\nMaya: + we need snorkel gear for the coast day',
  crossesNewYear: 'Sam: heading to Denver Dec 28 to Jan 2 for skiing\nLee: in!',
  pastMonthRollsOver: 'Ana: trip to New Orleans Mar 3-6\nok: sure',
  nothingFound: 'hello there\nwhat a week',
  empty: '',
};

/**
 * The inputs as plain data, saved in golden/inputs.json for the Swift tests in
 * apps/ios. After editing a scenario, run `npm run golden:inputs -w @mockpacker/core`.
 */
export const goldenInputs = {
  packing: Object.fromEntries(
    Object.entries(packingScenarios).map(([k, [trip, activities, weather]]) => [k, { trip, activities, weather }])
  ),
  outfits: outfitScenarios,
  readiness: Object.fromEntries(
    Object.entries(readinessScenarios).map(([k, input]) => [k, { today: READINESS_NOW.slice(0, 10), ...input }])
  ),
};
