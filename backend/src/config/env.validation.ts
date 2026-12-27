export interface AppEnv {
  NODE_ENV: string;
  PORT: number;
  ENABLE_MOCK_OTP: boolean;
  DATABASE_URL: string;
  DATA_ENCRYPTION_KEY: string;
  PHONE_HASH_SECRET: string;
  FIREBASE_PROJECT_ID: string;
  FIREBASE_CLIENT_EMAIL: string;
  FIREBASE_PRIVATE_KEY: string;
  DEV_JWT_SECRET: string;
  OTP_MAX_SENDS_PER_HOUR: number;
  OTP_RESEND_COOLDOWN_SECONDS: number;
  OTP_MAX_VERIFY_ATTEMPTS: number;
  SENTRY_DSN: string;
  CORS_ORIGINS: string;
}

export function isMockOtpEnabled(env: Record<string, unknown>): boolean {
  const raw = String(env.ENABLE_MOCK_OTP ?? 'false').trim().toLowerCase();
  return raw === 'true' || raw === '1';
}

export function validateEnv(config: Record<string, unknown>): AppEnv {
  const nodeEnv = String(config.NODE_ENV ?? 'development').trim().toLowerCase();
  const mockOtp = isMockOtpEnabled(config);

  // HARD SECURITY GUARD: refuse to start if mock OTP is enabled in production.
  if (nodeEnv === 'production' && mockOtp) {
    throw new Error(
      'FATAL: ENABLE_MOCK_OTP must NOT be enabled when NODE_ENV is production. Refusing to start.',
    );
  }

  const databaseUrl = String(config.DATABASE_URL ?? '').trim();
  if (!databaseUrl && nodeEnv !== 'test') {
    throw new Error('FATAL: DATABASE_URL is required.');
  }

  const encryptionKey = String(config.DATA_ENCRYPTION_KEY ?? '').trim();
  if (nodeEnv === 'production' && !/^[0-9a-fA-F]{64}$/.test(encryptionKey)) {
    throw new Error(
      'FATAL: DATA_ENCRYPTION_KEY must be a 64-char hex string (32 bytes) in production.',
    );
  }

  const phoneHashSecret = String(config.PHONE_HASH_SECRET ?? '').trim();
  if (nodeEnv === 'production' && phoneHashSecret.length < 32) {
    throw new Error(
      'FATAL: PHONE_HASH_SECRET must be at least 32 characters in production.',
    );
  }

  const devJwtSecret = String(config.DEV_JWT_SECRET ?? '').trim();
  if (mockOtp && nodeEnv !== 'production' && devJwtSecret.length < 16) {
    throw new Error(
      'FATAL: DEV_JWT_SECRET (min 16 chars) is required when ENABLE_MOCK_OTP=true.',
    );
  }

  const parsePositiveInt = (val: unknown, fallback: number): number => {
    const parsed = Number(val);
    return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
  };

  return {
    NODE_ENV: nodeEnv,
    PORT: parsePositiveInt(config.PORT, 3000),
    ENABLE_MOCK_OTP: mockOtp,
    DATABASE_URL: databaseUrl,
    DATA_ENCRYPTION_KEY: encryptionKey,
    PHONE_HASH_SECRET: phoneHashSecret,
    FIREBASE_PROJECT_ID: String(config.FIREBASE_PROJECT_ID ?? '').trim(),
    FIREBASE_CLIENT_EMAIL: String(config.FIREBASE_CLIENT_EMAIL ?? '').trim(),
    FIREBASE_PRIVATE_KEY: String(config.FIREBASE_PRIVATE_KEY ?? ''),
    DEV_JWT_SECRET: devJwtSecret,
    OTP_MAX_SENDS_PER_HOUR: parsePositiveInt(config.OTP_MAX_SENDS_PER_HOUR, 5),
    OTP_RESEND_COOLDOWN_SECONDS: parsePositiveInt(
      config.OTP_RESEND_COOLDOWN_SECONDS,
      60,
    ),
    OTP_MAX_VERIFY_ATTEMPTS: parsePositiveInt(config.OTP_MAX_VERIFY_ATTEMPTS, 5),
    SENTRY_DSN: String(config.SENTRY_DSN ?? '').trim(),
    CORS_ORIGINS: String(
      config.CORS_ORIGINS ?? 'http://localhost:3000,http://localhost:8080',
    ),
  };
}
