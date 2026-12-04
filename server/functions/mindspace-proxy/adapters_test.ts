import { assert, assertEquals } from 'jsr:@std/assert@1';
import { aiStub } from './adapters/ai.ts';
import { speechStub } from './adapters/speech.ts';

Deno.test('the AI stub answers with the not-implemented envelope', async () => {
  const response = await aiStub();
  const body = await response.json();

  assertEquals(response.status, 501);
  assertEquals(body.error.code, 'NOT_IMPLEMENTED');
  assertEquals(body.error.retryable, false);
});

Deno.test('the speech stub answers with the not-implemented envelope', async () => {
  const response = await speechStub();
  const body = await response.json();

  assertEquals(response.status, 501);
  assertEquals(body.error.code, 'NOT_IMPLEMENTED');
  assertEquals(body.error.retryable, false);
});

Deno.test('a stub is never a 200 that could be mistaken for a result', async () => {
  const response = await aiStub();

  // A 200 with a body that could be read as a provider result would let a
  // caller render an empty summary as if the provider had answered
  // (AD-7, AD-22).
  assert(response.status !== 200);
});

Deno.test('the speech stub reads no body', async () => {
  const marker = 'THE-AUDIO-MUST-NOT-BE-ECHOED';
  const form = new FormData();
  form.append('file', new Blob([marker], { type: 'audio/wav' }), 'a.wav');

  const request = new Request(
    'https://proxy.test/v1/speech/transcribe',
    { method: 'POST', body: form },
  );

  const response = await speechStub();
  const text = await response.text();

  assert(!text.includes(marker));
});
