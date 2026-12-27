import { IsBoolean, IsEnum, IsOptional, IsString, MaxLength } from 'class-validator';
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
}
