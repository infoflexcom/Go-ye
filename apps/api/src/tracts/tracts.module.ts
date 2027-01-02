import { Module } from '@nestjs/common';
import { PublicTractsController, TractsController } from './tracts.controller';
import { TractsService } from './tracts.service';

@Module({
  controllers: [TractsController, PublicTractsController],
  providers: [TractsService],
  exports: [TractsService],
})
export class TractsModule {}
