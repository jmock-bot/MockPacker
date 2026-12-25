import { useState, type FormEvent } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { Button, Field, TextInput, Warning } from '../components/ui';

type Mode = 'signin' | 'signup' | 'magic' | 'reset';

const TAGLINES: Record<Mode, string> = {
  signin: 'Welcome back — your trip is waiting.',
  signup: 'Start planning the trip everyone actually enjoys.',
  magic: 'We’ll email you a one-tap sign-in link.',
  reset: 'We’ll email you a password reset link.',
};

export function LoginPage() {
  const { session, loading, signIn, signUp, signInWithProvider, sendMagicLink, sendPasswordReset } =
    useAuth();
  const { toast } = useToast();
  const location = useLocation();
  const [mode, setMode] = useState<Mode>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [name, setName] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // New logins start on the Trips list; a genuine deep-link (e.g. /join/…)
  // is preserved, but the bare app entry (/) defers to /trips.
  const requested = (location.state as { from?: string } | null)?.from;
  const from = requested && requested !== '/' ? requested : '/trips';
  if (!loading && session) return <Navigate to={from} replace />;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    let msg: string | null = null;
    if (mode === 'signin') msg = await signIn(email, password);
    else if (mode === 'signup') {
      if (!name.trim()) msg = 'Enter your name so your travel group knows who you are.';
      else msg = await signUp(email, password, name.trim());
      if (!msg) toast('Account created! Check your email if confirmation is required.', 'success');
    } else if (mode === 'magic') {
      msg = await sendMagicLink(email);
      if (!msg) toast('Magic link sent — check your inbox.', 'success');
    } else {
      msg = await sendPasswordReset(email);
      if (!msg) toast('Password reset email sent.', 'success');
    }
    setError(msg);
    setBusy(false);
  };

  const oauth = async (provider: 'google' | 'apple') => {
    setError(null);
    const msg = await signInWithProvider(provider);
    if (msg) setError(msg);
  };

  return (
    <div className="flex min-h-dvh flex-col">
      <header className="px-6 pb-4 pt-[max(1.5rem,env(safe-area-inset-top))] text-center">
        <img
          src="/icons/icon-192.png"
          alt=""
          width={48}
          height={48}
          className="mx-auto mb-3 h-12 w-12 rounded-lg"
        />
        <h1 className="text-title text-ink">MockPacker</h1>
        <p className="mx-auto mt-1 max-w-sm text-body text-ink-soft">
          Turning group chats into group trips.
        </p>
      </header>

      <main className="plane-content mx-auto mb-6 w-[calc(100%-2rem)] max-w-md rounded-xl px-5 py-5">
        <h2 className="text-title text-ink">
          {mode === 'signup' ? 'Create your account' : mode === 'signin' ? 'Sign in' : mode === 'magic' ? 'Email me a link' : 'Reset password'}
        </h2>
        <p className="mb-4 text-body text-ink-soft">{TAGLINES[mode]}</p>

        <div className="flex flex-col gap-2">
          <Button variant="secondary" onClick={() => void oauth('google')}>
            <svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true">
              <path fill="#4285F4" d="M23.5 12.3c0-.8-.1-1.6-.2-2.3H12v4.5h6.4a5.5 5.5 0 0 1-2.4 3.6v3h3.9c2.3-2.1 3.6-5.2 3.6-8.8z" />
              <path fill="#34A853" d="M12 24c3.2 0 6-1.1 8-2.9l-3.9-3a7.2 7.2 0 0 1-10.8-3.8H1.2v3.1A12 12 0 0 0 12 24z" />
              <path fill="#FBBC05" d="M5.3 14.3a7.2 7.2 0 0 1 0-4.6V6.6H1.2a12 12 0 0 0 0 10.8l4.1-3.1z" />
              <path fill="#EA4335" d="M12 4.8c1.8 0 3.4.6 4.6 1.8L20 3.2A12 12 0 0 0 1.2 6.6l4.1 3.1A7.2 7.2 0 0 1 12 4.8z" />
            </svg>
            Continue with Google
          </Button>
          <Button variant="secondary" onClick={() => void oauth('apple')}>
            <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
              <path d="M16.7 12.9c0-2.4 2-3.6 2-3.6a4.4 4.4 0 0 0-3.5-1.9c-1.5-.1-2.9.9-3.6.9-.8 0-1.9-.9-3.2-.8a4.7 4.7 0 0 0-3.9 2.4c-1.7 2.9-.4 7.2 1.2 9.5.8 1.2 1.7 2.5 3 2.4 1.2 0 1.6-.8 3.1-.8s1.9.8 3.2.8 2.1-1.2 2.9-2.3a10 10 0 0 0 1.3-2.7 4.2 4.2 0 0 1-2.5-3.9zM14.1 5.2A4.2 4.2 0 0 0 15.1 2a4.3 4.3 0 0 0-2.8 1.5A4 4 0 0 0 11.3 6.6a3.6 3.6 0 0 0 2.8-1.4z" />
            </svg>
            Sign in with Apple
          </Button>
        </div>

        <div className="my-4 flex items-center gap-3 text-caption text-ink-faint" aria-hidden="true">
          <span className="h-px flex-1 bg-line" /> or <span className="h-px flex-1 bg-line" />
        </div>

        <form onSubmit={(e) => void submit(e)} className="flex flex-col gap-3">
          {mode === 'signup' && (
            <Field label="Your name" required>
              {(id) => (
                <TextInput
                  id={id}
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  autoComplete="name"
                  placeholder="Alex Rivera"
                />
              )}
            </Field>
          )}
          <Field label="Email" required>
            {(id) => (
              <TextInput
                id={id}
                type="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                autoComplete="email"
                placeholder="you@example.com"
              />
            )}
          </Field>
          {(mode === 'signin' || mode === 'signup') && (
            <Field label="Password" required>
              {(id) => (
                <TextInput
                  id={id}
                  type="password"
                  required
                  minLength={8}
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
                  placeholder={mode === 'signup' ? 'At least 8 characters' : 'Password'}
                />
              )}
            </Field>
          )}
          {mode === 'signin' && (
            <button
              type="button"
              className="inline-flex min-h-[44px] items-center self-end text-label font-semibold text-accent"
              onClick={() => setMode('reset')}
            >
              Forgot password?
            </button>
          )}

          {error && <Warning tone="rose">{error}</Warning>}

          <Button type="submit" loading={busy}>
            {busy
              ? 'One moment…'
              : mode === 'signin'
                ? 'Sign in'
                : mode === 'signup'
                  ? 'Create account'
                  : 'Send email'}
          </Button>
        </form>

        <div className="mt-4 flex flex-col gap-2">
          {mode === 'signin' ? (
            <>
              <Button variant="secondary" onClick={() => setMode('signup')}>
                New here? Create an account
              </Button>
              <Button variant="tertiary" onClick={() => setMode('magic')}>
                Email me a magic link instead
              </Button>
            </>
          ) : (
            <Button variant="secondary" onClick={() => setMode('signin')}>
              Back to sign in
            </Button>
          )}
        </div>
      </main>
    </div>
  );
}
