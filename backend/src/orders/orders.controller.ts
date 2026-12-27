import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { AppRole, OrderStatus } from '@prisma/client';
import { Response } from 'express';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AuthGuard } from '../common/guards/auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { AuthUser } from '../common/types/auth-user';
import {
  CreateOrderDto,
  RecordPaymentDto,
  UpdateOrderStatusDto,
  UploadPhotoDto,
} from './dto/order.dto';
import { OrdersService, UploadedPhotoFile } from './orders.service';

@Controller('orders')
@UseGuards(AuthGuard, RolesGuard)
@Roles(AppRole.HOME_TAILOR, AppRole.ORG_OWNER)
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Get('summary')
  getSummary(@CurrentUser() user: AuthUser) {
    return this.ordersService.getSummary(user.id);
  }

  @Get('qr/:qrToken')
  getByQrToken(
    @CurrentUser() user: AuthUser,
    @Param('qrToken') qrToken: string,
  ) {
    return this.ordersService.getByQrToken(user.id, qrToken);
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

  @Post(':id/photos')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: 5 * 1024 * 1024 },
    }),
  )
  uploadPhoto(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UploadPhotoDto,
    @UploadedFile() file?: UploadedPhotoFile,
  ) {
    if (!file) {
      throw new BadRequestException('Image file is required.');
    }
    return this.ordersService.uploadPhoto(user.id, id, dto.kind, file);
  }

  @Get(':id/photos/:photoId/file')
  async getPhotoFile(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
    @Res() res: Response,
  ) {
    const { photo, buffer } = await this.ordersService.getPhotoFile(
      user.id,
      id,
      photoId,
    );
    res.setHeader('Content-Type', photo.mimeType);
    res.setHeader('Cache-Control', 'private, max-age=300');
    res.send(buffer);
  }

  @Delete(':id/photos/:photoId')
  deletePhoto(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return this.ordersService.deletePhoto(user.id, id, photoId);
  }

  @Post(':id/notify-ready')
  notifyReady(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.ordersService.sendReadyNotification(user.id, id);
  }
}
