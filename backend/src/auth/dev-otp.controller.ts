import { Body, Controller, Ip, Post } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import { SendDevOtpDto, VerifyDevOtpDto } from './dto/dev-otp.dto';

/**
 * Only mounted into AuthModule when ENABLE_MOCK_OTP=true AND NODE_ENV !== 'production'.
 */
@Controller('auth/dev')
export class DevOtpController {
  constructor(private readonly authService: AuthService) {}

  @Post('send-otp')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  async sendOtp(@Body() dto: SendDevOtpDto, @Ip() ip: string) {
    return this.authService.sendDevOtp(dto.phone, ip);
  }

  @Post('verify-otp')
  @Throttle({ default: { limit: 15, ttl: 60_000 } })
  async verifyOtp(@Body() dto: VerifyDevOtpDto) {
    return this.authService.verifyDevOtp(dto.phone, dto.code);
  }
}
