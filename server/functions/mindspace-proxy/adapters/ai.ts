import { ErrorCode, errorEnvelope } from '../envelope.ts';

/**
 * The AI adapter's stub.
 *
 * The AI epic replaces this body with the real provider call. Until then the
 * route exists, so the AI epic does not wait on the host (AD-7), and it
 * answers with the standard error envelope — never HTTP 200 — so no caller
 * can mistake it for a provider result (AD-7, AD-22).
 *
 * The stub reads no body at all: it never parses the request, so a note
 * body cannot reach a log or an echo.
 */
export async function aiStub(): Promise<Response> {
  return errorEnvelope(
    ErrorCode.NOT_IMPLEMENTED,
    'The AI provider is not implemented yet.',
  );
}
