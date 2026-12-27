import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AppRole, DeletionRequestStatus, RoleStatus } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AuthGuard } from '../common/guards/auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { AuthUser } from '../common/types/auth-user';
import { AdminService } from './admin.service';
import {
  ResolveDeletionRequestDto,
  ResolveRoleRequestDto,
} from './dto/admin.dto';

@Controller('admin')
@UseGuards(AuthGuard, RolesGuard)
@Roles(AppRole.ADMIN)
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Get('role-requests')
  listRoleRequests(@Query('status') status?: RoleStatus) {
    return this.adminService.listRoleRequests(status ?? RoleStatus.PENDING);
  }

  @Patch('role-requests/:id')
  resolveRoleRequest(
    @CurrentUser() admin: AuthUser,
    @Param('id') id: string,
    @Body() dto: ResolveRoleRequestDto,
  ) {
    return this.adminService.resolveRoleRequest(admin.id, id, dto);
  }

  @Get('deletion-requests')
  listDeletionRequests(@Query('status') status?: DeletionRequestStatus) {
    return this.adminService.listDeletionRequests(status);
  }

  @Patch('deletion-requests/:id')
  resolveDeletionRequest(
    @CurrentUser() admin: AuthUser,
    @Param('id') id: string,
    @Body() dto: ResolveDeletionRequestDto,
  ) {
    return this.adminService.resolveDeletionRequest(admin.id, id, dto);
  }

  @Get('audit-logs')
  listAuditLogs(
    @Query('limit') limit?: string,
    @Query('offset') offset?: string,
  ) {
    return this.adminService.listAuditLogs(
      limit ? Number(limit) : undefined,
      offset ? Number(offset) : undefined,
    );
  }
}
