import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import type { Plugin } from 'vite';

/**
 * Writes dist/_headers with the site's Content-Security-Policy, which Netlify
 * applies to every static response.
 *
 * It is generated because two parts depend on the build: the Supabase project
 * (VITE_SUPABASE_URL) and the hash of the inline theme script in index.html.
 * The headers that never change are in netlify.toml.
 *
 * When the app starts using a new outside service, add its origin here;
 * otherwise the browser blocks it on the deployed site (but not in `npm run dev`).
 */
const WEATHER = ['https://api.open-meteo.com', 'https://geocoding-api.open-meteo.com'];

const IMAGES = [
  'https://*.gstatic.com', // product search thumbnails
  'https://serpapi.com', // product search thumbnails
  'https://picsum.photos', // demo trip photos…
  'https://fastly.picsum.photos', // …which redirect here
  'https://api.qrserver.com', // invite QR code
];

export function contentSecurityPolicy(html: string, supabaseUrl: string | undefined): string {
  const inlineScripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(
    ([, body]) => `'sha256-${createHash('sha256').update(body).digest('base64')}'`
  );
  const supabase = supabaseUrl ? new URL(supabaseUrl).origin : null;
  // Live sync uses a WebSocket, which needs its own ws(s):// entry.
  const supabaseConnect = supabase ? [supabase, supabase.replace(/^http/, 'ws')] : [];

  const directives: Record<string, string[]> = {
    'default-src': ["'self'"],
    'script-src': ["'self'", ...inlineScripts],
    'style-src': ["'self'"],
    'font-src': ["'self'"],
    'img-src': ["'self'", 'data:', ...(supabase ? [supabase] : []), ...IMAGES],
    'connect-src': ["'self'", ...supabaseConnect, ...WEATHER],
    'object-src': ["'none'"],
    'frame-src': ["'none'"],
    'base-uri': ["'none'"],
    'form-action': ["'self'"],
    'frame-ancestors': ["'none'"],
  };
  return Object.entries(directives)
    .map(([name, values]) => `${name} ${values.join(' ')}`)
    .join('; ');
}

export function securityHeaders(): Plugin {
  let outDir = '';
  let supabaseUrl: string | undefined;
  return {
    name: 'mockpacker-security-headers',
    apply: 'build',
    configResolved(config) {
      outDir = join(config.root, config.build.outDir);
      supabaseUrl = config.env.VITE_SUPABASE_URL;
    },
    writeBundle() {
      const html = readFileSync(join(outDir, 'index.html'), 'utf8');
      const csp = contentSecurityPolicy(html, supabaseUrl);
      writeFileSync(join(outDir, '_headers'), `/*\n  Content-Security-Policy: ${csp}\n`);
    },
  };
}
