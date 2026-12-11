import { Global, Module } from '@nestjs/common';
import { AuditService } from './audit.service';

/**
 * Cross-cutting services that every feature module may inject without importing
 * anything. Global on purpose: `AuditService` holds a failure counter, so a
 * second instance created by a feature module would report a different number
 * than the one a health check reads.
 */
@Global()
@Module({
  providers: [AuditService],
  exports: [AuditService],
})
export class CommonModule {}
