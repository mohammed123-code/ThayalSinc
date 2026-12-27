import { Injectable } from '@nestjs/common';

export interface SmsSendResult {
  mode: 'mock';
  accepted: boolean;
}

export abstract class SmsSenderService {
  abstract sendReadyForPickup(
    normalizedPhone: string,
    message: string,
  ): Promise<SmsSendResult>;
}

/**
 * Mock SMS sender for development. Never sends a real SMS.
 */
@Injectable()
export class MockSmsSenderService extends SmsSenderService {
  async sendReadyForPickup(
    _normalizedPhone: string,
    _message: string,
  ): Promise<SmsSendResult> {
    return { mode: 'mock', accepted: true };
  }
}
