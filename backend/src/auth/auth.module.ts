import { DynamicModule, Global, Module } from '@nestjs/common';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { DevOtpController } from './dev-otp.controller';
import { isMockOtpEnabled } from '../config/env.validation';

@Global()
@Module({})
export class AuthModule {
  static register(): DynamicModule {
    const nodeEnv = String(process.env.NODE_ENV ?? 'development')
      .trim()
      .toLowerCase();
    const enableDevOtp =
      nodeEnv !== 'production' && isMockOtpEnabled(process.env);

    return {
      module: AuthModule,
      controllers: enableDevOtp
        ? [AuthController, DevOtpController]
        : [AuthController],
      providers: [AuthService],
      exports: [AuthService],
    };
  }
}
