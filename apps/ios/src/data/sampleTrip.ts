import { addDays } from '@mockpacker/core/format';
import type { Activity, Outfit, PackingItem, Shipment, Theme, Trip, TripMember, WeatherDay } from '@mockpacker/core/types';

export interface TripData {
  trip: Trip;
  members: TripMember[];
  items: PackingItem[];
  activities: Activity[];
  outfits: Outfit[];
  themes: Theme[];
  shipments: Shipment[];
  weather: WeatherDay[];
}

/** Follows the web app's demo trip (supabase/migrations/002_demo.sql), leaving 12 days after `today`. */
export function sampleTrip(today: string): TripData {
  const trip_id = 'sample-trip';
  const created_at = `${today}T12:00:00Z`;
  const d = (n: number) => addDays(today, 12 + n);

  const member = (id: string, name: string, role: TripMember['role'], color: string): TripMember => ({
    id, trip_id, user_id: null, name, email: null, role, color, invite_code: null, joined: id === 'you',
  });
  const activity = (id: string, name: string, kind: string, date: string, start_time: string, location: string,
    dress_code: string, setting: string, intensity: string): Activity => ({
    id, trip_id, name, kind, date, start_time, end_time: null, location, dress_code, setting, intensity, equipment: null, notes: null,
  });
  const item = (member_id: string | null, name: string, category: string, packed: boolean, over: Partial<PackingItem> = {}): PackingItem => ({
    id: `${member_id ?? 'shared'}:${name}`, trip_id, member_id, name, category, packed, qty: 1, required: true, status: 'own', day: null,
    activity_id: null, last_minute: false, notes: null, photo_path: null, external_image_url: null, product_url: null, store: null,
    est_price: null, created_by: null, created_at, ...over,
  });
  const outfit = (id: string, member_id: string, date: string, title: string, top_item: string, bottom_item: string | null, shoes: string): Outfit => ({
    id, trip_id, member_id, date, title, top_item, bottom_item, shoes, outerwear: null, accessories: null, notes: null, product_links: null,
    photo_path: null, external_image_url: null, chosen: true, approved: false, created_by: null,
  });
  const shipment = (id: string, over: Partial<Shipment>): Shipment => ({
    id, trip_id, member_id: 'nia', packing_item_id: null, carrier: 'other', tracking_number: null, tracking_url: null, retailer: null,
    order_number: null, status: 'in_transit', eta_date: null, last_scan: null, last_scan_at: null, created_at, ...over,
  });
  const weather = (n: number, tMin: number, tMax: number, precipProb: number, code: number): WeatherDay => ({
    date: d(n), tMin, tMax, precipProb, windMax: 9, code,
  });

  return {
    trip: {
      id: trip_id, owner_id: 'you', name: 'Cousins’ Beach Week', trip_type: 'group', city: 'Hilton Head Island', region: 'South Carolina',
      country: 'United States', lodging_type: 'rental', lodging_name: 'Sea Oats Beach House', address: null, depart_location: 'Atlanta, GA',
      transport: 'car', start_date: d(0), end_date: d(4), travelers_count: 4, laundry_available: true, lat: null, lon: null, notes: null,
      is_demo: true, created_at,
    },
    members: [
      member('you', 'You', 'owner', '#6E1423'),
      member('maya', 'Maya', 'organizer', '#0E7490'),
      member('jordan', 'Jordan', 'traveler', '#A16207'),
      member('nia', 'Nia', 'traveler', '#15803D'),
    ],
    activities: [
      activity('drive', 'Drive down + check-in', 'road_trip', d(0), '09:00', 'I-16 to Hilton Head', 'casual', 'mixed', 'low'),
      activity('beach', 'Beach + pool day', 'beach', d(1), '10:00', 'Coligny Beach', 'swim', 'outdoor', 'moderate'),
      activity('kayak', 'Kayak eco tour', 'outdoor', d(2), '08:30', 'Broad Creek Marina', 'athletic', 'outdoor', 'high'),
      activity('dinner', 'Formal dinner', 'formal_dinner', d(3), '19:00', 'The Ocean Room', 'formal', 'indoor', 'low'),
      activity('photos', 'Family beach photos', 'photography', d(4), '18:00', 'Folly Field Beach', 'themed', 'outdoor', 'low'),
    ],
    themes: [
      {
        id: 'all-white', trip_id, name: 'All-White Beach Photos', date: d(4), description: null, colors: 'white, cream, tan',
        dress_code: 'All-white resort wear', suggested_clothing: null, required_accessories: 'Barefoot or tan sandals, no logos',
        status: 'approved', created_by: null,
      },
    ],
    items: [
      item('you', 'Driver’s license', 'Travel documents', true, { day: d(0), last_minute: true }),
      item('you', 'Beach house confirmation', 'Travel documents', true, { day: d(0), notes: 'Saved offline in email' }),
      item('you', 'T-shirts', 'Clothing', true, { qty: 5 }),
      item('you', 'Shorts', 'Clothing', true, { qty: 3 }),
      item('you', 'Swimsuit', 'Clothing', true, { qty: 2, day: d(1), activity_id: 'beach' }),
      item('you', 'White linen outfit', 'Clothing', false, { day: d(4), activity_id: 'photos', notes: 'Theme day' }),
      item('you', 'Toiletry kit', 'Toiletries', false, { last_minute: true }),
      item('you', 'Phone charger', 'Electronics', false, { last_minute: true }),
      item('maya', 'Sundresses', 'Clothing', true, { qty: 3 }),
      item('maya', 'Swimsuit + cover-up', 'Clothing', true, { qty: 2, day: d(1), activity_id: 'beach' }),
      item('maya', 'Formal dress', 'Clothing', true, { day: d(3), activity_id: 'dinner', notes: 'For The Ocean Room' }),
      item('maya', 'Sunscreen SPF 50', 'Toiletries', false, { qty: 2, status: 'need', day: d(1), notes: 'Reef-safe' }),
      item('jordan', 'Polo shirts', 'Clothing', false, { qty: 3 }),
      item('jordan', 'Navy blazer', 'Clothing', false, { day: d(3), activity_id: 'dinner', notes: 'Required for dinner' }),
      item('jordan', 'Water shoes', 'Shoes', false, { status: 'need', day: d(2), activity_id: 'kayak', notes: 'For kayak tour' }),
      item('nia', 'White maxi dress', 'Clothing', false, { status: 'ordered', day: d(4), activity_id: 'photos', notes: 'Theme day photos' }),
      item('nia', 'Sandals', 'Shoes', true, { status: 'delivered' }),
      item(null, 'First-aid kit', 'Emergency supplies', false, { notes: 'Anyone can pack it' }),
      item(null, 'Beach umbrella + chairs', 'Outdoor equipment', false, { required: false, day: d(1), notes: 'Fits in the cargo box' }),
      item(null, 'Car snacks + cooler', 'Food and snacks', false, { status: 'need', day: d(0), last_minute: true }),
    ],
    outfits: [
      outfit('o1', 'you', d(4), 'All-white linen', 'White linen shirt', 'Cream chinos', 'Tan sandals'),
      outfit('o2', 'maya', d(3), 'Ocean Room formal', 'Emerald midi dress', null, 'Nude heels'),
      outfit('o3', 'jordan', d(3), 'Dinner classic', 'White dress shirt + navy blazer', 'Gray slacks', 'Brown loafers'),
    ],
    shipments: [
      shipment('sandals', { packing_item_id: 'nia:Sandals', carrier: 'ups', retailer: 'DSW', status: 'delivered', eta_date: addDays(today, -1) }),
      shipment('dress', { packing_item_id: 'nia:White maxi dress', carrier: 'fedex', retailer: 'Nordstrom', status: 'delayed', eta_date: d(-1) }),
    ],
    weather: [weather(0, 71, 84, 10, 1), weather(1, 73, 88, 15, 0), weather(2, 72, 85, 45, 61), weather(3, 70, 83, 20, 2), weather(4, 71, 86, 5, 0)],
  };
}
