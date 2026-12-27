import { isMockOtpEnabled, validateEnv } from './env.validation';

describe('env.validation', () => {
  const validDevBase = {
    NODE_ENV: 'development',
    DATABASE_URL: 'postgresql://user:pass@localhost:5432/db',
    DATA_ENCRYPTION_KEY: 'a'.repeat(64),
    PHONE_HASH_SECRET: 's'.repeat(32),
  };

  it('keeps ENABLE_MOCK_OTP off by default', () => {
    expect(isMockOtpEnabled({})).toBe(false);
    const parsed = validateEnv(validDevBase);
    expect(parsed.ENABLE_MOCK_OTP).toBe(false);
  });

  it('refuses to start when ENABLE_MOCK_OTP is true in production', () => {
    expect(() =>
      validateEnv({
        ...validDevBase,
        NODE_ENV: 'production',
        ENABLE_MOCK_OTP: 'true',
        DEV_JWT_SECRET: 'd'.repeat(24),
      }),
    ).toThrow(/ENABLE_MOCK_OTP/);
  });

  it('allows production start when ENABLE_MOCK_OTP is false and keys are strong', () => {
    const parsed = validateEnv({
      ...validDevBase,
      NODE_ENV: 'production',
      ENABLE_MOCK_OTP: 'false',
    });
    expect(parsed.NODE_ENV).toBe('production');
    expect(parsed.ENABLE_MOCK_OTP).toBe(false);
  });

  it('requires strong DATA_ENCRYPTION_KEY in production', () => {
    expect(() =>
      validateEnv({
        ...validDevBase,
        NODE_ENV: 'production',
        DATA_ENCRYPTION_KEY: 'too-short',
      }),
    ).toThrow(/DATA_ENCRYPTION_KEY/);
  });

  it('requires DEV_JWT_SECRET when mock OTP is enabled in development', () => {
    expect(() =>
      validateEnv({
        ...validDevBase,
        ENABLE_MOCK_OTP: 'true',
        DEV_JWT_SECRET: '',
      }),
    ).toThrow(/DEV_JWT_SECRET/);
  });
});
