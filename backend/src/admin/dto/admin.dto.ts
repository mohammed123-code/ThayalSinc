import {
  IsArray,
  IsBoolean,
  IsEnum,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { DeletionRequestStatus } from '@prisma/client';

export enum RoleDecision {
  APPROVE = 'APPROVE',
  REJECT = 'REJECT',
}

export class ResolveRoleRequestDto {
  @IsEnum(RoleDecision)
  decision!: RoleDecision;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  notes?: string;
}

export class ResolveDeletionRequestDto {
  @IsEnum(DeletionRequestStatus)
  status!: DeletionRequestStatus;

  @IsString()
  @MaxLength(1000)
  resolutionNotes!: string;

  @IsOptional()
  @IsBoolean()
  unlinkedOwnershipVerified?: boolean;

  /**
   * Optional list of specific unlinked customer record IDs whose ownership
   * the admin has verified. Other family members on the same phone number
   * are NEVER touched.
   */
  @IsOptional()
  @IsArray()
  @IsUUID('4', { each: true })
  unlinkedCustomerIds?: string[];
}
