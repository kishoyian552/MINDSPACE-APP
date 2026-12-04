import { assert, assertEquals } from 'jsr:@std/assert@1';
import { ErrorCode, errorEnvelope, okEnvelope } from './envelope.ts';

Deno.test('the error envelope has exactly one shape', async () => {
  const response = errorEnvelope(
    ErrorCode.NOT_IMPLEMENTED,
    'The AI provider is not implemented yet.',
  );
  const body = await response.json();

  assertEquals(Object.keys(body), ['error']);
  assertEquals(Object.keys(body.error).sort(), [
    'code',
    'message',
    'retryable',
  ]);
  assertEquals(body.error.code, 'NOT_IMPLEMENTED');
  assertEquals(body.error.retryable, false);
});

Deno.test('a stub is never a 200', async () => {
  const response = errorEnvelope(
    ErrorCode.NOT_IMPLEMENTED,
    'The AI provider is not implemented yet.',
  );

  assertEquals(response.status, 501);
  assert(response.status !== 200);
});

Deno.test('each code carries its own status', async () => {
  const cases: Array<[string, number, boolean]> = [
    [ErrorCode.NOT_IMPLEMENTED, 501, false],
    [ErrorCode.UNAUTHORIZED, 401, false],
    [ErrorCode.FORBIDDEN, 403, false],
    [ErrorCode.NOT_FOUND, 404, false],
    [ErrorCode.METHOD_NOT_ALLOWED, 405, false],
    [ErrorCode.INVALID_REQUEST, 400, false],
    [ErrorCode.PAYLOAD_TOO_LARGE, 413, false],
    [ErrorCode.PROVIDER_UNAVAILABLE, 502, true],
    [ErrorCode.PROVIDER_TIMEOUT, 504, true],
    [ErrorCode.INTERNAL, 500, true],
  ];

  for (const [code, status, retryable] of cases) {
    const response = errorEnvelope(code, 'A message.');
    assertEquals(response.status, status, code);
    const body = await response.json();
    assertEquals(body.error.retryable, retryable, code);
  }
});

Deno.test('the envelope is json', async () => {
  const response = errorEnvelope(ErrorCode.INTERNAL, 'A message.');

  assertEquals(
    response.headers.get('content-type'),
    'application/json',
  );
});

Deno.test('the success envelope carries the body it is given', async () => {
  const response = okEnvelope({ summary: 'A summary.' });
  const body = await response.json();

  assertEquals(response.status, 200);
  assertEquals(body.summary, 'A summary.');
});
