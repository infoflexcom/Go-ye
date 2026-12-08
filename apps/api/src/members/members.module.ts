import { Module } from '@nestjs/common';
import { ConflictsService } from '../common/conflicts.service';
import { MembersController } from './members.controller';
import { MembersService } from './members.service';

@Module({
  controllers: [MembersController],
  providers: [MembersService, ConflictsService],
  exports: [MembersService],
})
export class MembersModule {}
