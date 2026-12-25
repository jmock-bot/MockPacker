import { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useTrip } from '../context/TripContext';
import { useToast } from '../context/ToastContext';
import { daysUntil, shortDate } from '../lib/format';
import {
  Button,
  Card,
  Chip,
  ConfirmDialog,
  EmptyState,
  IconButton,
  SectionTitle,
  SkeletonCard,
  SkeletonScreen,
} from '../components/ui';
import { Icon, type IconName } from '../components/Icon';
import { ImportChatModal } from '../components/ImportChatModal';
import type { Trip } from '../lib/types';

const TYPE_ICONS: Record<Trip['trip_type'], IconName> = {
  personal: 'user',
  family: 'users',
  business: 'briefcase',
  romantic: 'heart',
  group: 'users',
  event: 'party',
};

export function TripsPage() {
  const { trips, tripsLoading, activeTrip, setActiveTripId, deleteTrip, seedDemo, redeemInvite } =
    useTrip();
  const { toast } = useToast();
  const navigate = useNavigate();
  const [confirmDelete, setConfirmDelete] = useState<Trip | null>(null);
  const [joinCode, setJoinCode] = useState('');
  const [seeding, setSeeding] = useState(false);
  const [importOpen, setImportOpen] = useState(false);

  if (tripsLoading)
    return (
      <SkeletonScreen label="Loading trips">
        <div className="grid gap-3 sm:grid-cols-2">
          <SkeletonCard />
          <SkeletonCard />
        </div>
      </SkeletonScreen>
    );

  return (
    <div className="flex flex-col gap-4">
      <header className="hero-glide flex items-end justify-between gap-3 pt-2">
        <div className="min-w-0">
          <h1 className="text-label text-ink-soft">Your trips</h1>
          <p className="mt-1 truncate text-title text-ink">
            {activeTrip
              ? [activeTrip.city, activeTrip.region].filter(Boolean).join(', ') || activeTrip.name
              : 'Plan the next destination'}
          </p>
          <p className="mt-1 text-body text-ink-soft">
            {trips.length} trip{trips.length === 1 ? '' : 's'}
            {activeTrip ? ` · Active: ${activeTrip.name}` : ''}
          </p>
        </div>
        <Button className="shrink-0 whitespace-nowrap" onClick={() => navigate('/trips/new')}><Icon name="plus" size={16} /> Plan a Trip</Button>
      </header>

      <button
        type="button"
        onClick={() => setImportOpen(true)}
        className="plane-content motion-safe-transform flex min-h-[56px] items-center gap-3 rounded-lg px-4 py-3 text-left transition-[transform] duration-press ease-press active:scale-[.98]"
      >
        <Icon name="comment" size={20} className="shrink-0 text-ink-soft" />
        <span className="flex-1 text-body font-semibold text-ink">
          Or create a trip from a group chat
        </span>
        <Icon name="chevron-right" size={18} className="shrink-0 text-accent" />
      </button>
      <ImportChatModal open={importOpen} onClose={() => setImportOpen(false)} />

      {trips.length === 0 ? (
        <EmptyState
          icon="briefcase"
          title="No trips yet"
          body="Plan your first trip, join one with an invitation code, or explore the demo."
          action={
            <Button
              variant="secondary"
              disabled={seeding}
              onClick={() => {
                setSeeding(true);
                void seedDemo().then((r) => {
                  setSeeding(false);
                  if (r.ok) toast('Demo trip loaded!', 'success');
                  else toast(r.error ?? 'Could not load the demo.', 'error');
                });
              }}
            >
              {seeding ? 'Loading…' : <><Icon name="sparkle" size={16} /> Load a demo trip</>}
            </Button>
          }
        />
      ) : (
        <div className="grid gap-3 sm:grid-cols-2">
          {trips.map((t) => {
            const dd = daysUntil(t.start_date);
            const isActive = activeTrip?.id === t.id;
            const destination = [t.city, t.region].filter(Boolean).join(', ') || 'Destination TBD';
            return (
              <Card key={t.id} className="!p-0 overflow-hidden">
                <div className="border-b border-line bg-cream px-5 py-4">
                  <p className="flex items-center gap-1.5 text-label text-ink-soft">
                    <Icon name="pin" size={14} className="shrink-0" />
                    <span className="truncate">{destination}</span>
                  </p>
                  <p className="mt-1 flex items-center gap-2 text-title text-ink">
                    <Icon name={TYPE_ICONS[t.trip_type]} size={18} className="shrink-0 text-ink-soft" />
                    <span className="truncate">{t.name}</span>
                    {t.is_demo && <Chip tone="info">Demo</Chip>}
                  </p>
                </div>
                <div className="flex flex-wrap items-center justify-between gap-2 px-5 py-4">
                  <div className="min-w-0">
                    <p className="text-caption text-ink-soft">
                      {shortDate(t.start_date)} – {shortDate(t.end_date)}
                    </p>
                    {dd != null && dd >= 0 && (
                      <p className="mt-1">
                        <Chip tone="info">{dd === 0 ? 'Departs today' : `In ${dd} day${dd === 1 ? '' : 's'}`}</Chip>
                      </p>
                    )}
                  </div>
                  <div className="flex items-center gap-1">
                    {isActive ? (
                      <Chip tone="success">Active trip</Chip>
                    ) : (
                      <Button
                        onClick={() => {
                          setActiveTripId(t.id);
                          navigate('/');
                        }}
                      >
                        Open
                      </Button>
                    )}
                    <IconButton label={`Delete ${t.name}`} onClick={() => setConfirmDelete(t)}>
                      <Icon name="trash" size={16} />
                    </IconButton>
                  </div>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <Card>
        <SectionTitle>Join a trip with a code</SectionTitle>
        <form
          className="flex gap-2"
          onSubmit={(e) => {
            e.preventDefault();
            if (!joinCode.trim()) return;
            void redeemInvite(joinCode).then((r) => {
              if (r.ok) {
                toast('You joined the trip!', 'success');
                setJoinCode('');
                navigate('/');
              } else toast(r.error ?? 'That code did not work.', 'error');
            });
          }}
        >
          <input
            value={joinCode}
            onChange={(e) => setJoinCode(e.target.value)}
            placeholder="Paste invitation code"
            aria-label="Invitation code"
            className="min-h-[44px] w-full rounded-md border border-line-control bg-card px-3 text-body text-ink placeholder:text-ink-soft focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/15"
          />
          <Button type="submit" disabled={!joinCode.trim()} className="shrink-0">
            Join
          </Button>
        </form>
        <p className="mt-2 text-caption text-ink-faint">
          Or open the invitation link your organizer shared — it looks like{' '}
          <code className="break-all">{window.location.origin}/join/…</code>
        </p>
      </Card>

      <p className="text-center text-caption text-ink-faint">
        Looking for your packing list? Open a trip, then head to{' '}
        <Link to="/packing" className="underline underline-offset-2">Packing</Link>.
      </p>

      <ConfirmDialog
        open={confirmDelete != null}
        onClose={() => setConfirmDelete(null)}
        onConfirm={() => {
          if (!confirmDelete) return;
          void deleteTrip(confirmDelete.id).then((r) => {
            if (r.ok) toast('Trip deleted.', 'success');
            else toast(r.error ?? 'Only the trip owner can delete a trip.', 'error');
          });
        }}
        title={`Delete “${confirmDelete?.name ?? ''}”?`}
        body="This permanently removes the trip, its packing lists, photos, comments, and shipments for everyone in the group. This cannot be undone."
        confirmLabel="Delete trip"
      />
    </div>
  );
}
