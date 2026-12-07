import { Module } from '@nestjs/common';
import { ConvertsController } from './converts.controller';
import { ConvertsService } from './converts.service';

@Module({
  controllers: [ConvertsController],
  providers: [ConvertsService],
  exports: [ConvertsService],
})
export class ConvertsModule {}
