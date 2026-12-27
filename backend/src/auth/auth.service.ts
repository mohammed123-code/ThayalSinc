import {
  ForbiddenException,
  HttpException,
  HttpStatus,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { RoleStatus } from '@prisma/client';
import { randomInt } from 'crypto';
import * as admin from 'firebase-admin';
import * as jwt from 'jsonwebtoken';
import { CryptoService } from '../common/crypto/crypto.service';
import { AuthUser } from '../common/types/auth-user';
import { PrismaService } from '../prisma/prisma.service';

interface VerifiedIdentity {
  firebaseUid: string | null;
  phoneNumber: string;
}

@Injectable()
export class AuthService {
  private firebaseInitialized = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly config: ConfigService,
  ) {
    this.initFirebaseIfConfigured();
  }

  private get mockOtpEnabled(): boolean {
    const nodeEnv = this.config.get<string>('NODE_ENV') ?? 'development';
    const enabled = this.config.get<boolean>('ENABLE_MOCK_OTP') === true;
    return nodeEnv !== 'production' && enabled;
  }

  private initFirebaseIfConfigured(): void {
    if (admin.apps.length > 0) {
      this.firebaseInitialized = true;
      return;
    }

    const projectId = this.config.get<string>('FIREBASE_PROJECT_ID') ?? '';
    const clientEmail = this.config.get<string>('FIREBASE_CLIENT_EMAIL') ?? '';
    const privateKeyRaw =
      this.config.get<string>('FIREBASE_PRIVATE_KEY') ?? '';

    if (projectId && clientEmail && privateKeyRaw) {
      admin.initializeApp({
        credential: admin.credential.cert({
          projectId,
          clientEmail,
          privateKey: privateKeyRaw.replace(/\\n/g, '\n'),
        }),
      });
      this.firebaseInitialized = true;
    }
  }

  /**
   * Issues a dev-only mock OTP challenge with rate limiting.
   * Refuses unconditionally if mock OTP is not enabled or in production.
   */
  async sendDevOtp(
    rawPhone: string,
    ipAddress?: string,
  ): Promise<{ sent: boolean; expiresInSeconds: number; devCode: string }> {
    if (!this.mockOtpEnabled) {
      throw new ForbiddenException('Mock OTP is disabled.');
    }

    const normalized = this.crypto.normalizePhone(rawPhone);
    const phoneHash = this.crypto.hashPhone(normalized);
    const now = new Date();
    const oneHourAgo = new Date(now.getTime() - 60 * 60 * 1000);
    const cooldownSeconds =
      this.config.get<number>('OTP_RESEND_COOLDOWN_SECONDS') ?? 60;
    const maxSendsPerHour =
      this.config.get<number>('OTP_MAX_SENDS_PER_HOUR') ?? 5;
    const maxAttempts = this.config.get<number>('OTP_MAX_VERIFY_ATTEMPTS') ?? 5;

    const recentChallenges = await this.prisma.otpChallenge.findMany({
      where: {
        phoneHash,
        createdAt: { gte: oneHourAgo },
      },
      orderBy: { createdAt: 'desc' },
    });

    if (recentChallenges.length >= maxSendsPerHour) {
      throw new HttpException(
        'Too many OTP requests for this phone number. Try again later.',
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    const latest = recentChallenges[0];
    if (latest) {
      const elapsedSeconds = (now.getTime() - latest.createdAt.getTime()) / 1000;
      if (elapsedSeconds < cooldownSeconds) {
        throw new HttpException(
          `Please wait ${Math.ceil(cooldownSeconds - elapsedSeconds)} seconds before requesting another OTP.`,
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
    }

    const code = String(randomInt(100000, 999999));
    const codeHash = this.crypto.hashOtp(phoneHash, code);
    const expiresInSeconds = 300;
    const expiresAt = new Date(now.getTime() + expiresInSeconds * 1000);

    await this.prisma.otpChallenge.create({
      data: {
        phoneHash,
        codeHash,
        ipAddress: ipAddress ?? null,
        maxAttempts,
        expiresAt,
      },
    });

    return { sent: true, expiresInSeconds, devCode: code };
  }

  /**
   * Verifies a dev-only mock OTP challenge and returns a signed dev JWT.
   */
  async verifyDevOtp(
    rawPhone: string,
    code: string,
  ): Promise<{ token: string; user: AuthUser; needsRoleSelection: boolean }> {
    if (!this.mockOtpEnabled) {
      throw new ForbiddenException('Mock OTP is disabled.');
    }

    const normalized = this.crypto.normalizePhone(rawPhone);
    const phoneHash = this.crypto.hashPhone(normalized);
    const now = new Date();

    const challenge = await this.prisma.otpChallenge.findFirst({
      where: {
        phoneHash,
        consumedAt: null,
        expiresAt: { gt: now },
      },
      orderBy: { createdAt: 'desc' },
    });

    if (!challenge) {
      throw new UnauthorizedException('OTP expired or not found.');
    }

    if (challenge.verifyAttempts >= challenge.maxAttempts) {
      throw new HttpException(
        'Too many invalid OTP attempts. Request a new code.',
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    const expectedHash = this.crypto.hashOtp(phoneHash, code);
    if (!this.crypto.safeEqual(expectedHash, challenge.codeHash)) {
      await this.prisma.otpChallenge.update({
        where: { id: challenge.id },
        data: { verifyAttempts: { increment: 1 } },
      });
      throw new UnauthorizedException('Invalid OTP code.');
    }

    await this.prisma.otpChallenge.update({
      where: { id: challenge.id },
      data: { consumedAt: now },
    });

    const user = await this.findOrCreateUser({
      firebaseUid: null,
      phoneNumber: normalized,
    });

    const devSecret = this.config.get<string>('DEV_JWT_SECRET') ?? '';
    const token = jwt.sign(
      {
        sub: user.id,
        phone: normalized,
        mode: 'dev-mock-otp',
      },
      devSecret,
      { expiresIn: '24h' },
    );

    return {
      token,
      user,
      needsRoleSelection: user.roles.length === 0,
    };
  }

  /**
   * Verifies either a Firebase ID token or (in dev with mock OTP enabled) a dev JWT.
   */
  async verifyTokenToIdentity(token: string): Promise<VerifiedIdentity> {
    if (this.mockOtpEnabled) {
      const devSecret = this.config.get<string>('DEV_JWT_SECRET') ?? '';
      try {
        const decoded = jwt.verify(token, devSecret) as jwt.JwtPayload;
        if (decoded.mode === 'dev-mock-otp' && typeof decoded.phone === 'string') {
          return {
            firebaseUid: null,
            phoneNumber: this.crypto.normalizePhone(decoded.phone),
          };
        }
      } catch {
        // Fall through to Firebase verification if configured.
      }
    }

    if (!this.firebaseInitialized) {
      throw new UnauthorizedException('Authentication provider is not configured.');
    }

    try {
      const decoded = await admin.auth().verifyIdToken(token);
      if (!decoded.phone_number) {
        throw new UnauthorizedException('Phone number is missing from verified token.');
      }
      return {
        firebaseUid: decoded.uid,
        phoneNumber: this.crypto.normalizePhone(decoded.phone_number),
      };
    } catch {
      throw new UnauthorizedException('Invalid or expired authentication token.');
    }
  }

  async verifyAndUpsertUser(
    token: string,
  ): Promise<{ user: AuthUser; needsRoleSelection: boolean }> {
    const identity = await this.verifyTokenToIdentity(token);
    const user = await this.findOrCreateUser(identity);
    return {
      user,
      needsRoleSelection: user.roles.length === 0,
    };
  }

  async authenticateBearerToken(token: string): Promise<AuthUser> {
    const identity = await this.verifyTokenToIdentity(token);
    const phoneHash = this.crypto.hashPhone(identity.phoneNumber);

    const user = await this.prisma.user.findFirst({
      where: {
        OR: [
          ...(identity.firebaseUid ? [{ firebaseUid: identity.firebaseUid }] : []),
          { phoneHash },
        ],
        isActive: true,
        deletedAt: null,
      },
      include: {
        roles: true,
      },
    });

    if (!user) {
      throw new UnauthorizedException('User account not found or deactivated.');
    }

    return this.toAuthUser(user);
  }

  async findOrCreateUser(identity: VerifiedIdentity): Promise<AuthUser> {
    const phoneHash = this.crypto.hashPhone(identity.phoneNumber);
    const existing = await this.prisma.user.findFirst({
      where: {
        OR: [
          ...(identity.firebaseUid ? [{ firebaseUid: identity.firebaseUid }] : []),
          { phoneHash },
        ],
      },
      include: { roles: true },
    });

    if (existing) {
      if (existing.deletedAt || !existing.isActive) {
        throw new ForbiddenException('This account is deactivated.');
      }
      if (identity.firebaseUid && !existing.firebaseUid) {
        const updated = await this.prisma.user.update({
          where: { id: existing.id },
          data: { firebaseUid: identity.firebaseUid },
          include: { roles: true },
        });
        return this.toAuthUser(updated);
      }
      return this.toAuthUser(existing);
    }

    const created = await this.prisma.user.create({
      data: {
        firebaseUid: identity.firebaseUid,
        phoneEncrypted: this.crypto.encrypt(identity.phoneNumber),
        phoneHash,
        phoneLast4: this.crypto.extractLast4(identity.phoneNumber),
      },
      include: { roles: true },
    });

    return this.toAuthUser(created);
  }

  toAuthUser(user: {
    id: string;
    firebaseUid: string | null;
    phoneLast4: string;
    displayName: string;
    preferredLanguage: 'en' | 'ta';
    unitPreference: 'in' | 'cm';
    roles: { role: any; status: RoleStatus }[];
  }): AuthUser {
    return {
      id: user.id,
      firebaseUid: user.firebaseUid,
      phoneLast4: user.phoneLast4,
      displayName: user.displayName,
      preferredLanguage: user.preferredLanguage,
      unitPreference: user.unitPreference,
      roles: user.roles.map((r) => ({ role: r.role, status: r.status })),
      activeRoles: user.roles
        .filter((r) => r.status === RoleStatus.ACTIVE)
        .map((r) => r.role),
    };
  }
}
