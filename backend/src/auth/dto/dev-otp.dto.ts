import { IsString, Matches, MinLength } from 'class-validator';

export class SendDevOtpDto {
  @IsString()
  @MinLength(10)
  @Matches(/^\+?[0-9\s-]{10,15}$/, {
    message: 'Enter a valid phone number.',
  })
  phone!: string;
}

export class VerifyDevOtpDto {
  @IsString()
  @MinLength(10)
  @Matches(/^\+?[0-9\s-]{10,15}$/, {
    message: 'Enter a valid phone number.',
  })
  phone!: string;

  @IsString()
  @Matches(/^\d{6}$/, {
    message: 'OTP must be a 6-digit code.',
  })
  code!: string;
}
