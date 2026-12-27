import {
  ForbiddenException,
  HttpException,
  HttpStatus,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { CryptoService } from '../common/crypto/crypto.service';
import { AuthService } from './auth.service';

describe('AuthService (mock OTP guard & rate limiting)', () => {
  const keyHex = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  const hashSecret = 'test-hmac-secret-at-least-32-chars-long';

  const makeService = (overrides: Record<string, unknown> = {}) => {
    const config = new ConfigService({
      NODE_ENV: 'development',
      ENABLE_MOCK_OTP: true,
      DATA_ENCRYPTION_KEY: keyHex,
      PHONE_HASH_SECRET: hashSecret,
      DEV_JWT_SECRET: 'dev-jwt-secret-at-least-16',
      OTP_MAX_SENDS_PER_HOUR: 2,
      OTP_RESEND_COOLDOWN_SECONDS: 60,
      OTP_MAX_VERIFY_ATTEMPTS: 3,
      ...overrides,
    });

    const crypto = new CryptoService(config);
    const challenges: any[] = [];
    const prisma: any = {
      otpChallenge: {
        findMany: jest.fn().mockImplementation(async () => challenges),
        findFirst: jest
          .fn()
          .mockImplementation(async () => challenges[0] ?? null),
        create: jest.fn().mockImplementation(async ({ data }) => {
          const row = {
            id: `otp-${challenges.length + 1}`,
            verifyAttempts: 0,
            consumedAt: null,
            createdAt: new Date(),
            ...data,
          };
          challenges.unshift(row);
          return row;
        }),
        update: jest.fn().mockImplementation(async ({ data }) => {
          if (data.verifyAttempts?.increment) {
            challenges[0].verifyAttempts += data.verifyAttempts.increment;
          }
          if (data.consumedAt) {
            challenges[0].consumedAt = data.consumedAt;
          }
          return challenges[0];
        }),
      },
      user: {
        findFirst: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockImplementation(async ({ data }) => ({
          id: 'user-1',
          firebaseUid: null,
          phoneLast4: data.phoneLast4,
          displayName: '',
          preferredLanguage: 'en',
          unitPreference: 'in',
          roles: [],
        })),
      },
    };

    return {
      service: new AuthService(prisma, crypto, config),
      prisma,
      challenges,
    };
  };

  it('refuses mock OTP when disabled', async () => {
    const { service } = makeService({ ENABLE_MOCK_OTP: false });
    await expect(service.sendDevOtp('+919876543210')).rejects.toThrow(
      ForbiddenException,
    );
    await expect(service.verifyDevOtp('+919876543210', '123456')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('enforces resend cooldown and max hourly OTP limit', async () => {
    const { service, challenges } = makeService();
    const first = await service.sendDevOtp('+919876543210', '127.0.0.1');
    expect(first.sent).toBe(true);
    expect(first.devCode).toMatch(/^\d{6}$/);

    // Immediate resend hits cooldown (429)
    try {
      await service.sendDevOtp('+919876543210', '127.0.0.1');
      fail('Expected 429 cooldown');
    } catch (err) {
      expect(err).toBeInstanceOf(HttpException);
      expect((err as HttpException).getStatus()).toBe(
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    // Backdate first challenge past cooldown -> second send allowed
    challenges[0].createdAt = new Date(Date.now() - 120_000);
    await service.sendDevOtp('+919876543210', '127.0.0.1');

    // Backdate latest -> third send hits max 2/hour (429)
    challenges[0].createdAt = new Date(Date.now() - 120_000);
    try {
      await service.sendDevOtp('+919876543210', '127.0.0.1');
      fail('Expected 429 max sends per hour');
    } catch (err) {
      expect(err).toBeInstanceOf(HttpException);
      expect((err as HttpException).getStatus()).toBe(
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  });

  it('verifies valid OTP, encrypts phone on user creation, and issues JWT', async () => {
    const { service, prisma } = makeService();
    const { devCode } = await service.sendDevOtp('+919876543210');

    await expect(
      service.verifyDevOtp('+919876543210', '000000'),
    ).rejects.toThrow(UnauthorizedException);

    const verified = await service.verifyDevOtp('+919876543210', devCode);
    expect(verified.token).toBeTruthy();
    expect(verified.needsRoleSelection).toBe(true);
    expect(prisma.user.create).toHaveBeenCalledTimes(1);
    const createdArg = prisma.user.create.mock.calls[0][0].data;
    expect(createdArg.phoneEncrypted.startsWith('v1:')).toBe(true);
    expect(createdArg.phoneLast4).toBe('3210');
  });
});
