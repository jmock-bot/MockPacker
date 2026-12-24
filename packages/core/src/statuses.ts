import type { BagStatus, PackingItem, ShipmentStatus, ThemeStatus, TripRole } from './types.ts';

/* Status order and wording. Colors belong to each app. */

export const BAG_STATUSES: BagStatus[] = ['need', 'considering', 'own', 'ordered', 'shipped', 'delivered'];

export const BAG_STATUS_LABELS: Record<BagStatus, string> = {
  need: 'Need',
  considering: 'Considering',
  own: 'Own',
  ordered: 'Ordered',
  shipped: 'Shipped',
  delivered: 'Delivered',
};

/** Statuses that mean "the traveler physically has this item". */
export const IN_HAND: BagStatus[] = ['own', 'delivered'];

export const SHIPMENT_STATUSES: ShipmentStatus[] = [
  'order_placed',
  'preparing',
  'shipped',
  'in_transit',
  'out_for_delivery',
  'delivered',
  'delayed',
  'exception',
  'returned',
];

export const SHIPMENT_STATUS_LABELS: Record<ShipmentStatus, string> = {
  order_placed: 'Order placed',
  preparing: 'Preparing',
  shipped: 'Shipped',
  in_transit: 'In transit',
  out_for_delivery: 'Out for delivery',
  delivered: 'Delivered',
  delayed: 'Delayed',
  exception: 'Exception',
  returned: 'Returned',
};

export const THEME_STATUS_LABELS: Record<ThemeStatus, string> = {
  proposed: 'Proposed',
  voting: 'Voting',
  approved: 'Approved',
};

export const PACKING_CATEGORIES = [
  'Travel documents',
  'Clothing',
  'Shoes',
  'Outerwear',
  'Undergarments',
  'Toiletries',
  'Grooming',
  'Medication',
  'Electronics',
  'Chargers',
  'Work equipment',
  'Entertainment',
  'Food and snacks',
  "Children's items",
  'Outdoor equipment',
  'Sports equipment',
  'Emergency supplies',
  'Destination-specific',
  'Activity-specific',
  'Other',
] as const;

/** Group items by category, in checklist order. Unknown categories go last. */
export function groupByCategory(items: PackingItem[]): { category: string; items: PackingItem[] }[] {
  const order: readonly string[] = PACKING_CATEGORIES;
  const rank = (c: string) => order.indexOf(c) + 1 || order.length + 1;
  const groups = new Map<string, PackingItem[]>();
  for (const item of items) groups.set(item.category, [...(groups.get(item.category) ?? []), item]);
  return [...groups]
    .map(([category, grouped]) => ({ category, items: grouped }))
    .sort((a, b) => rank(a.category) - rank(b.category));
}

export const ROLE_META: Record<TripRole, { label: string; blurb: string }> = {
  owner: { label: 'Trip Owner', blurb: 'Full control — edits everything, manages travelers, can delete the trip' },
  organizer: { label: 'Organizer', blurb: 'Edits itinerary, themes, and assignments; moderates comments' },
  traveler: { label: 'Traveler', blurb: 'Manages their own list, outfits, photos, comments, and votes' },
  viewer: { label: 'Viewer', blurb: 'Can view the trip but not make changes' },
};

export const DRESS_CODES = ['casual', 'smart casual', 'business', 'formal', 'athletic', 'swim', 'themed'];

export const TRANSPORTS = ['flight', 'car', 'train', 'cruise', 'bus', 'other'];
export const LODGING_TYPES = ['hotel', 'resort', 'cruise', 'campground', 'rental', 'venue', 'family/friends'];
export const TRIP_TYPES = ['personal', 'family', 'business', 'romantic', 'group', 'event'] as const;
