import { Global, Module } from '@nestjs/common';
import {
  MockSmsSenderService,
  SmsSenderService,
} from './sms-sender.service';

@Global()
@Module({
  providers: [
    {
      provide: SmsSenderService,
      useClass: MockSmsSenderService,
    },
  ],
  exports: [SmsSenderService],
})
export class SmsModule {}
