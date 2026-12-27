import { Injectable, NotFoundException } from '@nestjs/common';
import { promises as fs } from 'fs';
import * as path from 'path';

export abstract class PhotoStorageService {
  abstract save(storageKey: string, data: Buffer): Promise<void>;
  abstract read(storageKey: string): Promise<Buffer>;
  abstract delete(storageKey: string): Promise<void>;
}

/**
 * Development private local-disk storage under backend/uploads/.
 * Replaceable with a Cloudflare R2 implementation behind PhotoStorageService.
 */
@Injectable()
export class LocalDiskPhotoStorage extends PhotoStorageService {
  private readonly rootDir = path.resolve(process.cwd(), 'uploads');

  private resolveSafePath(storageKey: string): string {
    const cleanKey = storageKey.replace(/\\/g, '/').replace(/^\/+/, '');
    const fullPath = path.resolve(this.rootDir, cleanKey);
    if (!fullPath.startsWith(this.rootDir + path.sep)) {
      throw new Error('Invalid storage key path.');
    }
    return fullPath;
  }

  async save(storageKey: string, data: Buffer): Promise<void> {
    const fullPath = this.resolveSafePath(storageKey);
    await fs.mkdir(path.dirname(fullPath), { recursive: true });
    await fs.writeFile(fullPath, data);
  }

  async read(storageKey: string): Promise<Buffer> {
    const fullPath = this.resolveSafePath(storageKey);
    try {
      return await fs.readFile(fullPath);
    } catch {
      throw new NotFoundException('Photo file not found in storage.');
    }
  }

  async delete(storageKey: string): Promise<void> {
    const fullPath = this.resolveSafePath(storageKey);
    try {
      await fs.unlink(fullPath);
    } catch {
      // Ignore missing file on cleanup.
    }
  }
}
