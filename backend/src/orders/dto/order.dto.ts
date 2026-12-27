import {
  IsDateString,
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { OrderStatus, PaymentMethod, PaymentType, PhotoKind } from '@prisma/client';

export class CreateOrderDto {
  @IsUUID()
  customerId!: string;

  @IsOptional()
  @IsString()
  @MaxLength(64)
  clientDraftId?: string;

  @IsOptional()
  @IsUUID()
  measurementId?: string;

  @IsString()
  @MinLength(1)
  @MaxLength(80)
  garmentType!: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(500)
  quantity?: number;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  notes?: string;

  @IsDateString()
  dueDate!: string;

  /** Total price stored as whole paise (never floating point). e.g. ₹800 = 80000 */
  @IsInt()
  @Min(1)
  @Max(100_000_000)
  pricePaise!: number;

  /** Optional initial advance recorded atomically in whole paise. */
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(100_000_000)
  advancePaise?: number;

  @IsOptional()
  @IsEnum(PaymentMethod)
  advanceMethod?: PaymentMethod;
}

export class UpdateOrderStatusDto {
  @IsEnum(OrderStatus)
  status!: OrderStatus;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  notes?: string;
}

export class RecordPaymentDto {
  /** Payment amount in whole paise (positive integer). */
  @IsInt()
  @Min(1)
  @Max(100_000_000)
  amountPaise!: number;

  @IsEnum(PaymentType)
  paymentType!: PaymentType;

  @IsOptional()
  @IsEnum(PaymentMethod)
  method?: PaymentMethod;

  @IsOptional()
  @IsString()
  @MaxLength(300)
  notes?: string;

  @IsOptional()
  @IsDateString()
  paidAt?: string;
}

export class UploadPhotoDto {
  @IsEnum(PhotoKind)
  kind!: PhotoKind;
}
