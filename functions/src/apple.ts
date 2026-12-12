import { createPrivateKey, sign } from "node:crypto";
import { logger } from "firebase-functions";

/** Contents of the APPLE_SIGN_IN secret. Use `{}` to leave revocation off. */
export interface AppleSignInConfig {
  /** Apple Developer Team ID. */
  teamId?: string;
  /** Key ID of the Sign in with Apple private key. */
  keyId?: string;
  /** The app's bundle ID: native Sign in with Apple on iOS/macOS. */
  clientId?: string;
  /** The Services ID: Sign in with Apple on Android and web. */
  servicesId?: string;
  /** The .p8 private key, PEM text. */
  privateKey?: string;
}

const APPLE_AUDIENCE = "https://appleid.apple.com";

type ReadyConfig = Required<Omit<AppleSignInConfig, "servicesId">>;

function isConfigured(config: AppleSignInConfig | undefined): config is AppleSignInConfig & ReadyConfig {
  return Boolean(
    config?.teamId && config.keyId && config.clientId &&
      config.privateKey?.includes("BEGIN PRIVATE KEY"),
  );
}

function base64url(input: Buffer | string): string {
  return Buffer.from(input).toString("base64url");
}

/** The ES256-signed client secret JWT Apple's REST API expects. */
function clientSecret(config: ReadyConfig, clientId: string): string {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: "ES256", kid: config.keyId }));
  const payload = base64url(
    JSON.stringify({
      iss: config.teamId,
      iat: now,
      exp: now + 300,
      aud: APPLE_AUDIENCE,
      sub: clientId,
    }),
  );
  const signature = sign("sha256", Buffer.from(`${header}.${payload}`), {
    key: createPrivateKey(config.privateKey),
    dsaEncoding: "ieee-p1363",
  });
  return `${header}.${payload}.${base64url(signature)}`;
}

/**
 * Revokes the user's Sign in with Apple grant (App Store guideline 5.1.1(v)).
 * The app passes a fresh authorization code from re-authentication; we swap it
 * for a refresh token and revoke that. Nothing is stored.
 *
 * `useServicesId` is true when the code came from the Android/web flow (issued
 * for the Services ID rather than the bundle ID).
 *
 * Returns whether a revocation was made. Never throws: deletion of the account
 * must not fail because Apple is unreachable or not configured.
 */
export async function revokeAppleSignIn(
  config: AppleSignInConfig | undefined,
  authorizationCode: string,
  useServicesId = false,
): Promise<boolean> {
  if (!isConfigured(config)) {
    logger.info("Sign in with Apple revocation skipped: not configured");
    return false;
  }
  const clientId = useServicesId ? config.servicesId : config.clientId;
  if (!clientId) {
    logger.info("Sign in with Apple revocation skipped: no Services ID configured");
    return false;
  }
  try {
    const secret = clientSecret(config, clientId);
    const tokenResp = await fetch(`${APPLE_AUDIENCE}/auth/token`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: secret,
        code: authorizationCode,
        grant_type: "authorization_code",
      }),
    });
    if (!tokenResp.ok) {
      logger.warn("Apple token exchange failed", { status: tokenResp.status });
      return false;
    }
    const { refresh_token: refreshToken } = (await tokenResp.json()) as { refresh_token?: string };
    if (!refreshToken) {
      logger.warn("Apple token exchange returned no refresh token");
      return false;
    }
    const revokeResp = await fetch(`${APPLE_AUDIENCE}/auth/revoke`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: secret,
        token: refreshToken,
        token_type_hint: "refresh_token",
      }),
    });
    if (!revokeResp.ok) {
      logger.warn("Apple token revocation failed", { status: revokeResp.status });
      return false;
    }
    return true;
  } catch (err) {
    logger.warn("Apple token revocation error", { message: (err as Error).message });
    return false;
  }
}
