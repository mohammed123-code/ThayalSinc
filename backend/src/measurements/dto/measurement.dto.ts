import {
  IsDateString,
  IsEnum,
  IsNotEmpty,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { MeasurementUnit } from '@prisma/client';

export class CreateMeasurementDto {
  @IsUUID()
  templateId!: string;

  @IsEnum(MeasurementUnit)
  unitUsed!: MeasurementUnit;

  @IsObject()
  @IsNotEmpty()
  values!: Record<string, number>;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  notes?: string;

  @IsOptional()
  @IsDateString()
  takenAt?: string;
}
