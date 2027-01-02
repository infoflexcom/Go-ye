import { Controller, Get } from '@nestjs/common';
import { ApiOkResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Public } from '../auth/guards';
import { DbService } from '../db/db.service';
import { HealthModel } from '../common/api-models';

@ApiTags('health')
@Controller()
export class HealthController {
  constructor(private readonly db: DbService) {}

  @Public()
  @Get('health')
  @ApiOperation({
    summary: 'Liveness + database reachability. No PII, no secrets.',
  })
  @ApiOkResponse({ type: HealthModel })
  async health(): Promise<HealthModel> {
    let database = 'down';
    let schema = false;
    try {
      await this.db.query('SELECT 1');
      database = 'up';
      schema = await this.db.schemaReady();
    } catch {
      database = 'down';
    }
    return {
      status: database === 'up' ? 'ok' : 'degraded',
      service: 'goye-api',
      version: '0.2.0',
      database,
      schema,
      timestamp: new Date().toISOString(),
    };
  }
}
