import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AppRole, OrderStatus } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AuthGuard } from '../common/guards/auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { AuthUser } from '../common/types/auth-user';
import {
  CreateOrderDto,
  RecordPaymentDto,
  UpdateOrderStatusDto,
} from './dto/order.dto';
import { OrdersService } from './orders.service';

@Controller('orders')
@UseGuards(AuthGuard, RolesGuard)
@Roles(AppRole.HOME_TAILOR, AppRole.ORG_OWNER)
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Get('summary')
  getSummary(@CurrentUser() user: AuthUser) {
    return this.ordersService.getSummary(user.id);
  }

  @Get()
  list(
    @CurrentUser() user: AuthUser,
    @Query('status') status?: OrderStatus,
    @Query('search') search?: string,
    @Query('dueFilter') dueFilter?: string,
  ) {
    return this.ordersService.list(user.id, { status, search, dueFilter });
  }

  @Post()
  create(@CurrentUser() user: AuthUser, @Body() dto: CreateOrderDto) {
    return this.ordersService.create(user.id, dto);
  }

  @Get(':id')
  getById(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.ordersService.getById(user.id, id);
  }

  @Patch(':id/status')
  updateStatus(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateOrderStatusDto,
  ) {
    return this.ordersService.updateStatus(user.id, id, dto);
  }

  @Post(':id/payments')
  recordPayment(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: RecordPaymentDto,
  ) {
    return this.ordersService.recordPayment(user.id, id, dto);
  }
}
