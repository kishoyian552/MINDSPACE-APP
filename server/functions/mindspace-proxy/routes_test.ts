import { assert, assertEquals } from 'jsr:@std/assert@1';
import { matchRoute, pathExists, ROUTES } from './routes.ts';

Deno.test('every route names a method, a path and a timeout', () => {
  for (const route of ROUTES) {
    assert(route.name.length > 0, 'the route has a name');
    assert(route.path.startsWith('/'), `${route.path} is absolute`);
    assert(
      route.method === 'GET' || route.method === 'POST',
      `${route.method} is a known method`,
    );
    assert(route.timeoutMs > 0, `${route.name} has a timeout`);
    assert(
      route.request === 'json' || route.request === 'multipart',
      `${route.name} declares its request shape`,
    );
  }
});

Deno.test('no two routes share a path and a method', () => {
  const seen = new Set<string>();
  for (const route of ROUTES) {
    const key = `${route.method} ${route.path}`;
    assert(!seen.has(key), `${key} is declared once`);
    seen.add(key);
  }
});

Deno.test('every route name is unique', () => {
  const seen = new Set<string>();
  for (const route of ROUTES) {
    assert(!seen.has(route.name), `${route.name} is declared once`);
    seen.add(route.name);
  }
});

Deno.test('the route table covers the AI and the speech adapter', () => {
  // The cloud epic ships the host with route scaffolding and one stub route
  // per adapter, so neither adapter epic waits on the host (AD-7).
  assert(ROUTES.some((route) => route.name.startsWith('ai.')));
  assert(ROUTES.some((route) => route.name.startsWith('speech.')));
});

Deno.test('the speech route is the multipart one', () => {
  const speech = ROUTES.find((route) => route.name === 'speech.transcribe');
  assertEquals(speech?.request, 'multipart');
});

Deno.test('a known route is matched', () => {
  const route = matchRoute('POST', '/v1/ai/summarize');

  assertEquals(route?.name, 'ai.summarize');
});

Deno.test('a trailing slash still matches', () => {
  const route = matchRoute('POST', '/v1/ai/summarize/');

  assertEquals(route?.name, 'ai.summarize');
});

Deno.test('an unknown path does not match', () => {
  assertEquals(matchRoute('POST', '/v1/ai/nothing'), null);
  assertEquals(pathExists('/v1/ai/nothing'), false);
});

Deno.test('a known path with the wrong method does not match', () => {
  assertEquals(matchRoute('GET', '/v1/ai/summarize'), null);
  assertEquals(pathExists('/v1/ai/summarize'), true);
});
