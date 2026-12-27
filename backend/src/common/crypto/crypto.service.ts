import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  createCipheriv,
  createDecipheriv,
  createHmac,
  randomBytes,
  timingSafeEqual,
} from 'crypto';

/**
 * Application-layer encryption & blind indexing service.
 * - Phone numbers & measurements are encrypted with AES-256-GCM (v1:iv:tag:ct).
 * - Phone numbers are indexed with HMAC-SHA256 for exact search without plaintext.
 */
@Injectable()
export class CryptoService {
  private readonly encryptionKey: Buffer;
  private readonly hashSecret: string;

  constructor(private readonly config: ConfigService) {
    const keyHex = this.config.get<string>('DATA_ENCRYPTION_KEY') ?? '';
    if (!/^[0-9a-fA-F]{64}$/.test(keyHex)) {
      throw new Error(
        'DATA_ENCRYPTION_KEY must be a 32-byte (64 hex char) key.',
      );
    }
    this.encryptionKey = Buffer.from(keyHex, 'hex');

    this.hashSecret = this.config.get<string>('PHONE_HASH_SECRET') ?? '';
    if (!this.hashSecret) {
      throw new Error('PHONE_HASH_SECRET is required.');
    }
  }

  /** Normalize an Indian/international phone number to E.164 format. */
  normalizePhone(raw: string): string {
    const digits = raw.replace(/[^\d+]/g, '');
    if (digits.startsWith('+')) {
      return digits;
    }
    if (digits.length === 10) {
      return `+91${digits}`;
    }
    return `+${digits}`;
  }

  extractLast4(normalizedPhone: string): string {
    const digits = normalizedPhone.replace(/\D/g, '');
    return digits.slice(-4);
  }

  /** Deterministic HMAC-SHA256 blind index for exact lookups. */
  hashPhone(rawPhone: string): string {
    const normalized = this.normalizePhone(rawPhone);
    return createHmac('sha256', this.hashSecret)
      .update(normalized)
      .digest('hex');
  }

  /** Hash a short-lived OTP code with HMAC-SHA256. */
  hashOtp(phoneHash: string, otpCode: string): string {
    return createHmac('sha256', this.hashSecret)
      .update(`${phoneHash}:${otpCode}`)
      .digest('hex');
  }

  /** Constant-time string comparison for hashes. */
  safeEqual(a: string, b: string): boolean {
    const bufA = Buffer.from(a, 'utf8');
    const bufB = Buffer.from(b, 'utf8');
    if (bufA.length !== bufB.length) return false;
    return timingSafeEqual(bufA, bufB);
  }

  /** Encrypt plaintext using AES-256-GCM. Format: v1:<iv_b64>:<tag_b64>:<ct_b64> */
  encrypt(plaintext: string): string {
    const iv = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', this.encryptionKey, iv);
    const encrypted = Buffer.concat([
      cipher.update(plaintext, 'utf8'),
      cipher.final(),
    ]);
    const tag = cipher.getAuthTag();
    return `v1:${iv.toString('base64')}:${tag.toString('base64')}:${encrypted.toString('base64')}`;
  }

  /** Decrypt ciphertext produced by encrypt(). */
  decrypt(payload: string): string {
    const parts = payload.split(':');
    if (parts.length !== 4 || parts[0] !== 'v1') {
      throw new Error('Invalid encrypted payload format.');
    }
    const iv = Buffer.from(parts[1], 'base64');
    const tag = Buffer.from(parts[2], 'base64');
    const ciphertext = Buffer.from(parts[3], 'base64');

    const decipher = createDecipheriv('aes-256-gcm', this.encryptionKey, iv);
    decipher.setAuthTag(tag);
    return Buffer.concat([
      decipher.update(ciphertext),
      decipher.final(),
    ]).toString('utf8');
  }
}
