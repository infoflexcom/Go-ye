import { Module } from '@nestjs/common';
import { ConflictsService } from '../common/conflicts.service';
import { SyncController } from './sync.controller';

@Module({
  controllers: [SyncController],
  providers: [ConflictsService],
})
export class SyncModule {}
