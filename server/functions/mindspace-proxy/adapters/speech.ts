import { ErrorCode, errorEnvelope } from '../envelope.ts';

/**
 * The speech adapter's stub.
 *
 * The voice epic replaces this body with the real provider call. Until then
 * the route exists, so the voice epic does not wait on the host (AD-7), and
 * it answers with the standard error envelope — never HTTP 200 — so no
 * caller can mistake it for a provider result (AD-7, AD-22).
 *
 * The stub reads no body at all. A multipart audio upload is discarded
 * without being parsed, logged or echoed — which is what keeps a transcript
 * out of the log (AD-7, AD-17).
 */
export async function speechStub(): Promise<Response> {
  return errorEnvelope(
    ErrorCode.NOT_IMPLEMENTED,
    'The speech provider is not implemented yet.',
  );
}
