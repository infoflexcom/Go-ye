import { Module } from '@nestjs/common';
import { DbModule } from '../db/db.module';
import { KpisController } from './kpis.controller';
import { KpisService } from './kpis.service';

@Module({
  imports: [DbModule],
  controllers: [KpisController],
  providers: [KpisService],
})
export class KpisModule {}
