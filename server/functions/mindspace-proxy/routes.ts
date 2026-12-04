import type { Caller } from './auth.ts';
import { aiStub } from './adapters/ai.ts';
import { speechStub } from './adapters/speech.ts';

/** What a route handler is given. */
export interface RouteContext {
  /** Who is calling. The JWT has already been verified (AD-7). */
  caller: Caller;
}

/** One route in the host's table. */
export interface ProxyRoute {
  /** The route's name — used in logs, never in a body. */
  name: string;
  /** The method this route answers. */
  method: 'GET' | 'POST';
  /** The path, relative to the function's base path. */
  path: string;
  /** The request shape, for the route table's documentation value. */
  request: 'json' | 'multipart';
  /** The timeout in milliseconds. */
  timeoutMs: number;
  /** The route's handler. */
  handler: (req: Request, ctx: RouteContext) => Promise<Response>;
}

/**
 * The route table — one table shared by every adapter (AD-7).
 *
 * The cloud epic publishes the **paths** and the **stub**. Each adapter epic
 * replaces its own stub and owns the exact body of its routes; the paths,
 * the auth mode, the error envelope and the logging policy are this host's
 * and do not change.
 *
 * The `/v1` prefix is the version boundary for the proxy contract, so a
 * future `/v2` is possible without breaking the adapters built against
 * `/v1`.
 */
export const ROUTES: ProxyRoute[] = [
  {
    name: 'ai.summarize',
    method: 'POST',
    path: '/v1/ai/summarize',
    request: 'json',
    timeoutMs: 30_000,
    handler: aiStub,
  },
  {
    name: 'ai.extractTasks',
    method: 'POST',
    path: '/v1/ai/tasks',
    request: 'json',
    timeoutMs: 30_000,
    handler: aiStub,
  },
  {
    name: 'ai.extractKeyInfo',
    method: 'POST',
    path: '/v1/ai/key-info',
    request: 'json',
    timeoutMs: 30_000,
    handler: aiStub,
  },
  {
    name: 'ai.proposeTags',
    method: 'POST',
    path: '/v1/ai/tags',
    request: 'json',
    timeoutMs: 30_000,
    handler: aiStub,
  },
  {
    name: 'ai.semanticSearch',
    method: 'POST',
    path: '/v1/ai/search',
    request: 'json',
    timeoutMs: 30_000,
    handler: aiStub,
  },
  {
    name: 'speech.transcribe',
    method: 'POST',
    path: '/v1/speech/transcribe',
    request: 'multipart',
    timeoutMs: 60_000,
    handler: speechStub,
  },
];

/** Finds the route for a method and a path, or null. */
export function matchRoute(
  method: string,
  path: string,
): ProxyRoute | null {
  const normalized = path.replace(/\/+$/, '') || '/';
  return (
    ROUTES.find(
      (route) =>
        route.path === normalized && route.method === method.toUpperCase(),
    ) ?? null
  );
}

/** Whether a path exists at all, under any method. */
export function pathExists(path: string): boolean {
  const normalized = path.replace(/\/+$/, '') || '/';
  return ROUTES.some((route) => route.path === normalized);
}
