import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AppRole, MeasurementUnit } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AuthGuard } from '../common/guards/auth.guard';
import { RolesGuard } from '../common/guards/roles.guard';
import { AuthUser } from '../common/types/auth-user';
import { CreateMeasurementDto } from './dto/measurement.dto';
import { MeasurementsService } from './measurements.service';

@Controller()
@UseGuards(AuthGuard, RolesGuard)
@Roles(AppRole.HOME_TAILOR, AppRole.ORG_OWNER)
export class MeasurementsController {
  constructor(private readonly measurementsService: MeasurementsService) {}

  private parseUnit(unit?: string): MeasurementUnit | undefined {
    if (unit === MeasurementUnit.in) return MeasurementUnit.in;
    if (unit === MeasurementUnit.cm) return MeasurementUnit.cm;
    return undefined;
  }

  @Get('customers/:customerId/measurements')
  getLatest(
    @CurrentUser() user: AuthUser,
    @Param('customerId', ParseUUIDPipe) customerId: string,
    @Query('unit') unit?: string,
  ) {
    return this.measurementsService.getLatestForCustomer(
      user.id,
      customerId,
      this.parseUnit(unit),
    );
  }

  @Get('customers/:customerId/measurements/history')
  getHistory(
    @CurrentUser() user: AuthUser,
    @Param('customerId', ParseUUIDPipe) customerId: string,
    @Query('templateId') templateId?: string,
    @Query('unit') unit?: string,
  ) {
    return this.measurementsService.getHistoryForCustomer(
      user.id,
      customerId,
      templateId,
      this.parseUnit(unit),
    );
  }

  @Post('customers/:customerId/measurements')
  createVersion(
    @CurrentUser() user: AuthUser,
    @Param('customerId', ParseUUIDPipe) customerId: string,
    @Body() dto: CreateMeasurementDto,
  ) {
    return this.measurementsService.createVersion(user.id, customerId, dto);
  }

  @Get('measurements/recheck-due')
  listRecheckDue(@CurrentUser() user: AuthUser) {
    return this.measurementsService.listRecheckDue(user.id);
  }

  @Get('measurements/:id')
  getById(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Query('unit') unit?: string,
  ) {
    return this.measurementsService.getById(
      user.id,
      id,
      this.parseUnit(unit),
    );
  }
}
