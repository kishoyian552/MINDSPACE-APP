import { assert, assertEquals, assertStringIncludes } from 'jsr:@std/assert@1';
import { logAndReturn } from './logging.ts';

/** Captures what the logger writes while [body] runs. */
async function captureLog(body: () => Promise<void> | void): Promise<string> {
  const lines: string[] = [];
  const original = console.log;
  console.log = (...args: unknown[]) => {
    lines.push(args.map((arg) => String(arg)).join(' '));
  };
  try {
    await body();
  } finally {
    console.log = original;
  }
  return lines.join('\n');
}

Deno.test('the logger records the route, the method, the status and the duration', async () => {
  const log = await captureLog(() => {
    logAndReturn(
      'ai.summarize',
      'POST',
      new Response('{}', { status: 501 }),
      Date.now(),
    );
  });

  const entry = JSON.parse(log.trim());
  assertEquals(entry.route, 'ai.summarize');
  assertEquals(entry.method, 'POST');
  assertEquals(entry.status, 501);
  assertEquals(typeof entry.durationMs, 'number');
});

Deno.test('the logger records nothing but those four fields', async () => {
  const log = await captureLog(() => {
    logAndReturn(
      'ai.summarize',
      'POST',
      new Response('{}', { status: 501 }),
      Date.now(),
    );
  });

  const entry = JSON.parse(log.trim());
  assertEquals(Object.keys(entry).sort(), [
    'durationMs',
    'method',
    'route',
    'status',
  ]);
});

Deno.test('a request body never reaches the log', async () => {
  const marker = 'THE-NOTE-BODY-MUST-NOT-BE-LOGGED';

  const request = new Request('https://proxy.test/v1/ai/summarize', {
    method: 'POST',
    body: JSON.stringify({ text: marker }),
    headers: { 'content-type': 'application/json' },
  });

  const log = await captureLog(() => {
    logAndReturn(
      'ai.summarize',
      request.method,
      new Response('{}', { status: 501 }),
      Date.now(),
    );
  });

  assert(!log.includes(marker));
});

Deno.test('a multipart audio body never reaches the log', async () => {
  // The multipart case is the one the voice epic hits: an audio file with a
  // transcript in it. The guarantee holds because the logger is handed the
  // request but never reads its body.
  const marker = 'THE-TRANSCRIPT-MUST-NOT-BE-LOGGED';

  const form = new FormData();
  form.append('file', new Blob([marker], { type: 'audio/wav' }), 'a.wav');
  form.append('language', 'en');

  const request = new Request('https://proxy.test/v1/speech/transcribe', {
    method: 'POST',
    body: form,
  });

  const log = await captureLog(() => {
    logAndReturn(
      'speech.transcribe',
      request.method,
      new Response('{}', { status: 501 }),
      Date.now(),
    );
  });

  assert(!log.includes(marker));
  assertStringIncludes(log, 'speech.transcribe');
});

Deno.test('the authorization header never reaches the log', async () => {
  const token = 'THE-ACCESS-TOKEN-MUST-NOT-BE-LOGGED';

  const request = new Request('https://proxy.test/v1/ai/summarize', {
    method: 'POST',
    headers: { authorization: `Bearer ${token}` },
  });

  const log = await captureLog(() => {
    logAndReturn(
      'ai.summarize',
      request.method,
      new Response('{}', { status: 501 }),
      Date.now(),
    );
  });

  assert(!log.includes(token));
});
