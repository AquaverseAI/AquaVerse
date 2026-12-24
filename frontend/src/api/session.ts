import { useSyncExternalStore } from 'react';

/** One sign-in. `id` changes with every sign-in, so nothing keyed by it survives a handoff. */
export interface Session {
  id: string;
  token: string;
  username: string;
  role: string;
}

const KEY = 'aquaverse_session';
const listeners = new Set<() => void>();
let requests = new AbortController();
let current = read();

function read(): Session | null {
  try {
    const saved = JSON.parse(localStorage.getItem(KEY) ?? 'null');
    return saved?.id && saved?.token ? saved : null;
  } catch {
    return null;
  }
}

/** Every session change goes through here: requests of the old one are aborted first. */
function replace(next: Session | null) {
  if (next?.id === current?.id) return;
  requests.abort();
  requests = new AbortController();
  current = next;
  window.history.replaceState(null, '', '/');
  listeners.forEach((listener) => listener());
}

// Signed out, or in as somebody else, in another tab. `key` is null after localStorage.clear().
window.addEventListener('storage', (event) => {
  if (event.key === KEY || event.key === null) replace(read());
});
// Written by earlier versions.
localStorage.removeItem('auth_token');
localStorage.removeItem('auth_user');

export const getSession = () => current;
export const sessionSignal = () => requests.signal;

export function startSession(session: Omit<Session, 'id'>) {
  const next = { ...session, id: crypto.randomUUID() };
  localStorage.setItem(KEY, JSON.stringify(next));
  replace(next);
}

/** Ends the session that `token` belongs to. A late answer to an older one changes nothing. */
export function endSession(token: string) {
  if (current?.token !== token) return;
  localStorage.removeItem(KEY);
  replace(null);
}

export function useSession(): Session | null {
  return useSyncExternalStore((listener) => {
    listeners.add(listener);
    return () => listeners.delete(listener);
  }, getSession);
}
