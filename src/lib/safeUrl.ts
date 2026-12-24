/**
 * Link checks for URLs people type in or that arrive from the database.
 *
 * Anything a traveler saves is shown to the whole trip, and rows can be written
 * without going through these forms, so check a link both when saving it and
 * again when rendering it. No dependencies: this file can be shared as is.
 */

/** Shown under a link field when safeLink() rejects what was typed. */
export const LINK_ERROR = 'Enter a web link that starts with https://';

/**
 * Returns a normalized http(s) URL, or null when the text isn't a web link.
 * A bare domain ("nordstrom.com/dresses") is treated as https. Links with an
 * embedded username or password are refused, because they can disguise the site
 * they lead to.
 */
export function safeLink(raw: string | null | undefined): string | null {
  const text = (raw ?? '').trim();
  let candidate: string;
  if (/^https?:\/\//i.test(text)) candidate = text;
  else if (/^[a-z0-9-]+(\.[a-z0-9-]+)+([/?#:]|$)/i.test(text)) candidate = `https://${text}`;
  else return null;
  try {
    const url = new URL(candidate);
    if (url.protocol !== 'https:' && url.protocol !== 'http:') return null;
    if (url.username || url.password) return null;
    return url.href;
  } catch {
    return null;
  }
}
