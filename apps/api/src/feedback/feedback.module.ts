import { Module } from '@nestjs/common';
import { DbModule } from '../db/db.module';
import {
  FeedbackController,
  FeatureRequestController,
} from './feedback.controller';
import { FeedbackService } from './feedback.service';

@Module({
  imports: [DbModule],
  controllers: [FeedbackController, FeatureRequestController],
  providers: [FeedbackService],
})
export class FeedbackModule {}
