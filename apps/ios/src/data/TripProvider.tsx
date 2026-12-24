import { todayIso } from '@mockpacker/core/format';
import { createContext, use, useCallback, useMemo, useState, type ReactNode } from 'react';
import { sampleTrip, type TripData } from './sampleTrip';

interface TripStore extends TripData {
  /** Sets a value rather than toggling, so repeating it is harmless once this syncs. */
  setItemPacked: (id: string, packed: boolean) => void;
}

const TripContext = createContext<TripStore | null>(null);

/**
 * Holds the sample trip in memory. This app has no Supabase client yet: sign-in
 * and a staging project come first, and it must not be pointed at production.
 */
export function TripProvider({ children }: { children: ReactNode }) {
  const [data, setData] = useState(() => sampleTrip(todayIso()));

  const setItemPacked = useCallback((id: string, packed: boolean) => {
    setData((prev) => ({ ...prev, items: prev.items.map((i) => (i.id === id ? { ...i, packed } : i)) }));
  }, []);

  const store = useMemo(() => ({ ...data, setItemPacked }), [data, setItemPacked]);
  return <TripContext value={store}>{children}</TripContext>;
}

export function useTrip(): TripStore {
  const store = use(TripContext);
  if (!store) throw new Error('useTrip must be used inside TripProvider');
  return store;
}
