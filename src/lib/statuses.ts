// Order and wording live in packages/core (shared with iOS); chip tones stay here.
import { BAG_STATUS_LABELS, SHIPMENT_STATUS_LABELS, THEME_STATUS_LABELS } from '@mockpacker/core/statuses';
import type { ChipTone } from '../components/ui';
import type { BagStatus, ShipmentStatus, ThemeStatus } from './types';

export * from '@mockpacker/core/statuses';

export const BAG_STATUS_META: Record<BagStatus, { label: string; tone: ChipTone }> = {
  need: { label: BAG_STATUS_LABELS.need, tone: 'danger' },
  considering: { label: BAG_STATUS_LABELS.considering, tone: 'warning' },
  own: { label: BAG_STATUS_LABELS.own, tone: 'neutral' },
  ordered: { label: BAG_STATUS_LABELS.ordered, tone: 'info' },
  shipped: { label: BAG_STATUS_LABELS.shipped, tone: 'info' },
  delivered: { label: BAG_STATUS_LABELS.delivered, tone: 'success' },
};

export const SHIPMENT_STATUS_META: Record<
  ShipmentStatus,
  { label: string; tone: ChipTone; done?: boolean; problem?: boolean }
> = {
  order_placed: { label: SHIPMENT_STATUS_LABELS.order_placed, tone: 'neutral' },
  preparing: { label: SHIPMENT_STATUS_LABELS.preparing, tone: 'neutral' },
  shipped: { label: SHIPMENT_STATUS_LABELS.shipped, tone: 'info' },
  in_transit: { label: SHIPMENT_STATUS_LABELS.in_transit, tone: 'info' },
  out_for_delivery: { label: SHIPMENT_STATUS_LABELS.out_for_delivery, tone: 'info' },
  delivered: { label: SHIPMENT_STATUS_LABELS.delivered, tone: 'success', done: true },
  delayed: { label: SHIPMENT_STATUS_LABELS.delayed, tone: 'warning', problem: true },
  exception: { label: SHIPMENT_STATUS_LABELS.exception, tone: 'danger', problem: true },
  returned: { label: SHIPMENT_STATUS_LABELS.returned, tone: 'danger', problem: true },
};

export const THEME_STATUS_META: Record<ThemeStatus, { label: string; tone: ChipTone }> = {
  proposed: { label: THEME_STATUS_LABELS.proposed, tone: 'neutral' },
  voting: { label: THEME_STATUS_LABELS.voting, tone: 'warning' },
  approved: { label: THEME_STATUS_LABELS.approved, tone: 'success' },
};
