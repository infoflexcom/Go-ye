import { Module } from '@nestjs/common';
import { FollowupModule } from '../followup/followup.module';
import { ConvertsController } from './converts.controller';
import { ConvertsService } from './converts.service';

@Module({
  imports: [FollowupModule],
  controllers: [ConvertsController],
  providers: [ConvertsService],
  exports: [ConvertsService],
})
export class ConvertsModule {}
