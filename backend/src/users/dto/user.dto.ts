import {
  ArrayNotEmpty,
  IsArray,
  IsBoolean,
  IsEnum,
  IsOptional,
  IsString,
  MaxLength,
} from 'class-validator';
import { AppRole, Language, MeasurementUnit } from '@prisma/client';

export const SIGNUP_ALLOWED_ROLES: readonly AppRole[] = [
  AppRole.CUSTOMER,
  AppRole.HOME_TAILOR,
  AppRole.ORG_OWNER,
  AppRole.SERVICE_PROVIDER,
] as const;

export class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @MaxLength(120)
  displayName?: string;

  @IsOptional()
  @IsEnum(Language)
  preferredLanguage?: Language;

  @IsOptional()
  @IsEnum(MeasurementUnit)
  unitPreference?: MeasurementUnit;
}

export class SelectRolesDto {
  @IsArray()
  @ArrayNotEmpty()
  @IsEnum(AppRole, { each: true })
  roles!: AppRole[];
}

export class CreateDeletionRequestDto {
  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string;

  @IsOptional()
  @IsBoolean()
  includesUnlinkedRecords?: boolean;
}
