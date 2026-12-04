/**
 * The one error shape every route returns (AD-7).
 *
 * Every failure the proxy produces — a missing token, an unknown route, a
 * provider that did not answer — comes back as this envelope and nothing
 * else. A stack trace, a bare string, or an HTML error page would all be
 * shapes the client would have to special-case.
 */
export interface ProxyError {
  code: string;
  message: string;
  retryable: boolean;
}

/** The canonical error codes, shared by every route. */
export const ErrorCode = {
  /** The adapter epic has not shipped yet. Never a 200 (AD-7). */
  NOT_IMPLEMENTED: 'NOT_IMPLEMENTED',
  /** The JWT is missing, malformed or invalid. */
  UNAUTHORIZED: 'UNAUTHORIZED',
  /** The caller is authenticated but not allowed to do this. */
  FORBIDDEN: 'FORBIDDEN',
  /** No such route. */
  NOT_FOUND: 'NOT_FOUND',
  /** The path exists but not for this method. */
  METHOD_NOT_ALLOWED: 'METHOD_NOT_ALLOWED',
  /** The body failed validation. */
  INVALID_REQUEST: 'INVALID_REQUEST',
  /** The multipart audio exceeds the limit. */
  PAYLOAD_TOO_LARGE: 'PAYLOAD_TOO_LARGE',
  /** The upstream provider failed. */
  PROVIDER_UNAVAILABLE: 'PROVIDER_UNAVAILABLE',
  /** The upstream provider did not answer in time. */
  PROVIDER_TIMEOUT: 'PROVIDER_TIMEOUT',
  /** An unexpected failure. */
  INTERNAL: 'INTERNAL',
} as const;

/** The HTTP status each code is returned with. */
const STATUS_BY_CODE: Record<string, number> = {
  [ErrorCode.NOT_IMPLEMENTED]: 501,
  [ErrorCode.UNAUTHORIZED]: 401,
  [ErrorCode.FORBIDDEN]: 403,
  [ErrorCode.NOT_FOUND]: 404,
  [ErrorCode.METHOD_NOT_ALLOWED]: 405,
  [ErrorCode.INVALID_REQUEST]: 400,
  [ErrorCode.PAYLOAD_TOO_LARGE]: 413,
  [ErrorCode.PROVIDER_UNAVAILABLE]: 502,
  [ErrorCode.PROVIDER_TIMEOUT]: 504,
  [ErrorCode.INTERNAL]: 500,
};

/** Whether a caller may sensibly try the same request again. */
const RETRYABLE_BY_CODE: Record<string, boolean> = {
  [ErrorCode.NOT_IMPLEMENTED]: false,
  [ErrorCode.UNAUTHORIZED]: false,
  [ErrorCode.FORBIDDEN]: false,
  [ErrorCode.NOT_FOUND]: false,
  [ErrorCode.METHOD_NOT_ALLOWED]: false,
  [ErrorCode.INVALID_REQUEST]: false,
  [ErrorCode.PAYLOAD_TOO_LARGE]: false,
  [ErrorCode.PROVIDER_UNAVAILABLE]: true,
  [ErrorCode.PROVIDER_TIMEOUT]: true,
  [ErrorCode.INTERNAL]: true,
};

/** Builds the error envelope for a code. */
export function errorEnvelope(code: string, message: string): Response {
  const status = STATUS_BY_CODE[code] ?? 500;
  const retryable = RETRYABLE_BY_CODE[code] ?? true;

  const body: { error: ProxyError } = {
    error: { code, message, retryable },
  };

  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

/** Builds a success envelope. */
export function okEnvelope(body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status: 200,
    headers: { 'content-type': 'application/json' },
  });
}
