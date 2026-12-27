import { ConfigService } from '@nestjs/config';
import { CryptoService } from './crypto.service';

describe('CryptoService', () => {
  const keyHex = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  const hashSecret = 'test-hmac-secret-at-least-32-chars-long';

  const makeService = () =>
    new CryptoService(
      new ConfigService({
        DATA_ENCRYPTION_KEY: keyHex,
        PHONE_HASH_SECRET: hashSecret,
      }),
    );

  it('encrypts and decrypts values with randomized IVs', () => {
    const crypto = makeService();
    const first = crypto.encrypt('+919876543210');
    const second = crypto.encrypt('+919876543210');

    expect(first).not.toEqual(second);
    expect(first.startsWith('v1:')).toBe(true);
    expect(crypto.decrypt(first)).toEqual('+919876543210');
    expect(crypto.decrypt(second)).toEqual('+919876543210');
  });

  it('produces deterministic HMAC blind index across phone formatting', () => {
    const crypto = makeService();
    const h1 = crypto.hashPhone('9876543210');
    const h2 = crypto.hashPhone('+91 98765-43210');
    const h3 = crypto.hashPhone('+919876543210');

    expect(h1).toEqual(h2);
    expect(h2).toEqual(h3);
    expect(h1).not.toEqual(crypto.hashPhone('9876543211'));
  });

  it('rejects tampered ciphertext', () => {
    const crypto = makeService();
    const enc = crypto.encrypt('sensitive');
    const parts = enc.split(':');
    parts[3] = Buffer.from('tampered').toString('base64');
    expect(() => crypto.decrypt(parts.join(':'))).toThrow();
  });

  it('compares hashes in constant time', () => {
    const crypto = makeService();
    expect(crypto.safeEqual('abc', 'abc')).toBe(true);
    expect(crypto.safeEqual('abc', 'abd')).toBe(false);
    expect(crypto.safeEqual('abc', 'ab')).toBe(false);
  });
});
