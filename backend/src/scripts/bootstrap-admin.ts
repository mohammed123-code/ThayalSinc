/**
 * Secure one-time CLI script to bootstrap the FIRST ADMIN account.
 * Never exposed as an HTTP endpoint.
 *
 * Usage:
 *   BOOTSTRAP_ADMIN_PHONE="+919876543210" \
 *   BOOTSTRAP_ADMIN_SECRET="min-24-char-one-time-secret" \
 *   BOOTSTRAP_ADMIN_DISPLAY_NAME="ThaiyalSync Admin" \
 *   npm run admin:bootstrap
 */
import { AppRole, AuditAction, PrismaClient, RoleStatus } from '@prisma/client';
import { createCipheriv, createHmac, randomBytes } from 'crypto';

function normalizePhone(raw: string): string {
  const digits = raw.replace(/[^\d+]/g, '');
  if (digits.startsWith('+')) return digits;
  if (digits.length === 10) return `+91${digits}`;
  return `+${digits}`;
}

function encrypt(plaintext: string, keyHex: string): string {
  const iv = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', Buffer.from(keyHex, 'hex'), iv);
  const encrypted = Buffer.concat([
    cipher.update(plaintext, 'utf8'),
    cipher.final(),
  ]);
  const tag = cipher.getAuthTag();
  return `v1:${iv.toString('base64')}:${tag.toString('base64')}:${encrypted.toString('base64')}`;
}

async function main() {
  const rawPhone = (process.env.BOOTSTRAP_ADMIN_PHONE ?? '').trim();
  const secret = (process.env.BOOTSTRAP_ADMIN_SECRET ?? '').trim();
  const displayName =
    (process.env.BOOTSTRAP_ADMIN_DISPLAY_NAME ?? 'ThaiyalSync Admin').trim();
  const encryptionKey = (process.env.DATA_ENCRYPTION_KEY ?? '').trim();
  const phoneHashSecret = (process.env.PHONE_HASH_SECRET ?? '').trim();

  if (!rawPhone) {
    throw new Error('BOOTSTRAP_ADMIN_PHONE is required.');
  }
  if (secret.length < 24) {
    throw new Error('BOOTSTRAP_ADMIN_SECRET must be at least 24 characters.');
  }
  if (!/^[0-9a-fA-F]{64}$/.test(encryptionKey)) {
    throw new Error('DATA_ENCRYPTION_KEY must be a 64-char hex string.');
  }
  if (!phoneHashSecret) {
    throw new Error('PHONE_HASH_SECRET is required.');
  }

  const prisma = new PrismaClient();
  try {
    const existingAdmin = await prisma.userRole.findFirst({
      where: { role: AppRole.ADMIN, status: RoleStatus.ACTIVE },
    });

    if (existingAdmin) {
      throw new Error(
        'An active ADMIN already exists. Refusing to bootstrap another admin.',
      );
    }

    const normalized = normalizePhone(rawPhone);
    const phoneHash = createHmac('sha256', phoneHashSecret)
      .update(normalized)
      .digest('hex');

    await prisma.$transaction(async (tx) => {
      let user = await tx.user.findUnique({ where: { phoneHash } });
      if (!user) {
        user = await tx.user.create({
          data: {
            phoneEncrypted: encrypt(normalized, encryptionKey),
            phoneHash,
            phoneLast4: normalized.replace(/\D/g, '').slice(-4),
            displayName,
          },
        });
      }

      await tx.userRole.upsert({
        where: { userId_role: { userId: user.id, role: AppRole.ADMIN } },
        create: {
          userId: user.id,
          role: AppRole.ADMIN,
          status: RoleStatus.ACTIVE,
          grantedAt: new Date(),
          notes: 'Bootstrapped via CLI script',
        },
        update: {
          status: RoleStatus.ACTIVE,
          grantedAt: new Date(),
          notes: 'Bootstrapped via CLI script',
        },
      });

      await tx.auditLog.create({
        data: {
          actorUserId: user.id,
          action: AuditAction.ADMIN_BOOTSTRAP,
          entityType: 'user_role',
          entityId: `${user.id}:ADMIN`,
          metadata: { source: 'cli-bootstrap' },
        },
      });
    });

    console.log('First ADMIN bootstrapped successfully.');
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((err) => {
  console.error(err.message ?? err);
  process.exit(1);
});
