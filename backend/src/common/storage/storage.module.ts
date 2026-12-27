import { Global, Module } from '@nestjs/common';
import {
  LocalDiskPhotoStorage,
  PhotoStorageService,
} from './photo-storage.service';

@Global()
@Module({
  providers: [
    {
      provide: PhotoStorageService,
      useClass: LocalDiskPhotoStorage,
    },
  ],
  exports: [PhotoStorageService],
})
export class StorageModule {}
