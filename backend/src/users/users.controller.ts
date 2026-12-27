import { Body, Controller, Get, Patch, Post, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { AuthGuard } from '../common/guards/auth.guard';
import { AuthUser } from '../common/types/auth-user';
import {
  CreateDeletionRequestDto,
  SelectRolesDto,
  UpdateProfileDto,
} from './dto/user.dto';
import { UsersService } from './users.service';

@Controller('users/me')
@UseGuards(AuthGuard)
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get()
  getMe(@CurrentUser() user: AuthUser) {
    return this.usersService.getMe(user.id);
  }

  @Patch()
  updateMe(@CurrentUser() user: AuthUser, @Body() dto: UpdateProfileDto) {
    return this.usersService.updateMe(user.id, dto);
  }

  @Post('roles')
  assignRoles(@CurrentUser() user: AuthUser, @Body() dto: SelectRolesDto) {
    return this.usersService.assignSignupRoles(user.id, dto);
  }

  @Post('deletion-request')
  createDeletionRequest(
    @CurrentUser() user: AuthUser,
    @Body() dto: CreateDeletionRequestDto,
  ) {
    return this.usersService.createDeletionRequest(user.id, dto);
  }

  @Get('deletion-requests')
  listMyDeletionRequests(@CurrentUser() user: AuthUser) {
    return this.usersService.listMyDeletionRequests(user.id);
  }
}
