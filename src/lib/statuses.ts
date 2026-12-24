// Order and wording live in packages/core (shared with iOS); Tailwind colors stay here.
import { BAG_STATUS_LABELS, SHIPMENT_STATUS_LABELS, THEME_STATUS_LABELS } from '@mockpacker/core/statuses';
import type { BagStatus, ShipmentStatus, ThemeStatus } from './types';

export * from '@mockpacker/core/statuses';

export const BAG_STATUS_META: Record<BagStatus, { label: string; chip: string }> = {
  need: { label: BAG_STATUS_LABELS.need, chip: 'bg-rose-100 text-rose-800 dark:bg-rose-500/15 dark:text-rose-300' },
  considering: { label: BAG_STATUS_LABELS.considering, chip: 'bg-amber-100 text-amber-800 dark:bg-amber-500/15 dark:text-amber-300' },
  own: { label: BAG_STATUS_LABELS.own, chip: 'bg-cream text-ink-soft' },
  ordered: { label: BAG_STATUS_LABELS.ordered, chip: 'bg-sky-100 text-sky-800 dark:bg-sky-500/15 dark:text-sky-300' },
  shipped: { label: BAG_STATUS_LABELS.shipped, chip: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-500/15 dark:text-indigo-300' },
  delivered: { label: BAG_STATUS_LABELS.delivered, chip: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-500/15 dark:text-emerald-300' },
};

export const SHIPMENT_STATUS_META: Record<
  ShipmentStatus,
  { label: string; chip: string; done?: boolean; problem?: boolean }
> = {
  order_placed: { label: SHIPMENT_STATUS_LABELS.order_placed, chip: 'bg-cream text-ink-soft' },
  preparing: { label: SHIPMENT_STATUS_LABELS.preparing, chip: 'bg-cream text-ink-soft' },
  shipped: { label: SHIPMENT_STATUS_LABELS.shipped, chip: 'bg-sky-100 text-sky-800 dark:bg-sky-500/15 dark:text-sky-300' },
  in_transit: { label: SHIPMENT_STATUS_LABELS.in_transit, chip: 'bg-sky-100 text-sky-800 dark:bg-sky-500/15 dark:text-sky-300' },
  out_for_delivery: { label: SHIPMENT_STATUS_LABELS.out_for_delivery, chip: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-500/15 dark:text-indigo-300' },
  delivered: { label: SHIPMENT_STATUS_LABELS.delivered, chip: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-500/15 dark:text-emerald-300', done: true },
  delayed: { label: SHIPMENT_STATUS_LABELS.delayed, chip: 'bg-amber-100 text-amber-900 dark:bg-amber-500/15 dark:text-amber-300', problem: true },
  exception: { label: SHIPMENT_STATUS_LABELS.exception, chip: 'bg-rose-100 text-rose-800 dark:bg-rose-500/15 dark:text-rose-300', problem: true },
  returned: { label: SHIPMENT_STATUS_LABELS.returned, chip: 'bg-rose-100 text-rose-800 dark:bg-rose-500/15 dark:text-rose-300', problem: true },
};

export const THEME_STATUS_META: Record<ThemeStatus, { label: string; chip: string }> = {
  proposed: { label: THEME_STATUS_LABELS.proposed, chip: 'bg-cream text-ink-soft' },
  voting: { label: THEME_STATUS_LABELS.voting, chip: 'bg-amber-100 text-amber-800 dark:bg-amber-500/15 dark:text-amber-300' },
  approved: { label: THEME_STATUS_LABELS.approved, chip: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-500/15 dark:text-emerald-300' },
};
