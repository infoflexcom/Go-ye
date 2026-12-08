import { BadRequestException, ValidationPipe } from '@nestjs/common';
import { ValidationError } from 'class-validator';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { DatabaseErrorFilter } from './common/errors';
import { codeForConstraint } from './common/error-codes';
import { assertConfiguration, corsOrigins } from './common/security';

export async function createApp() {
  // Before anything else: a production boot with a dev JWT secret or a superuser
  // database URL must not proceed at all (Phase 4.4).
  assertConfiguration();

  const app = await NestFactory.create(AppModule, {
    logger: ['error', 'warn', 'log'],
  });

  // Helmet's defaults are the ones that matter for an API: no sniffing, no
  // framing, no referrer leakage. CSP is left to the web deployment, which serves
  // the only HTML; the API itself returns JSON.
  app.use(
    helmet({
      contentSecurityPolicy: false,
      crossOriginResourcePolicy: { policy: 'same-site' },
    }),
  );

  // Behind a proxy (the pilot's Nginx/Caddy) the client IP lives in
  // X-Forwarded-For; without this every request looks like 10.0.0.1 and the
  // per-IP throttles and lockouts become one shared bucket.
  if (process.env.TRUST_PROXY) {
    const express = app.getHttpAdapter().getInstance() as {
      set: (k: string, v: unknown) => void;
    };
    const hops = Number(process.env.TRUST_PROXY);
    express.set(
      'trust proxy',
      Number.isFinite(hops) ? hops : process.env.TRUST_PROXY,
    );
  }

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: { enableImplicitConversion: true },
      // Phase 4.5: a validation failure carries a code the app can translate,
      // plus the offending field names, so the client can point at the field
      // rather than show a sentence in a language the user may not read.
      exceptionFactory: (errors: ValidationError[]) => {
        const fields: Record<string, string> = {};
        for (const e of errors) {
          const constraint = e.constraints
            ? Object.keys(e.constraints)[0]
            : 'unknown';
          fields[e.property] = codeForConstraint(constraint);
        }
        return new BadRequestException({
          code: 'validation_failed',
          message: 'One or more fields are invalid.',
          fields,
        });
      },
    }),
  );
  app.useGlobalFilters(new DatabaseErrorFilter());
  // Native clients send no Origin and are unaffected; a browser origin must be
  // named in CORS_ORIGINS in production (see corsOrigins()).
  app.enableCors({
    origin: corsOrigins(),
    credentials: true,
    methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE', 'OPTIONS'],
    allowedHeaders: [
      'authorization',
      'content-type',
      'accept',
      'x-client-uuid',
      'if-none-match',
    ],
    maxAge: 600,
  });

  const config = new DocumentBuilder()
    .setTitle('Go-Ye API')
    .setDescription(
      'RCCG Soul-Winning & Follow-Up Portal. Hierarchy: Admin > Country > Region > ' +
        'Province > Zone > Area > Parish. A user sees records whose unit path equals or ' +
        'descends from their own; Admin sees everything and drills down per country.',
    )
    .setVersion('0.2.0')
    .addBearerAuth()
    .build();

  const document = SwaggerModule.createDocument(app, config);
  SwaggerModule.setup('docs', app, document, {
    jsonDocumentUrl: 'openapi.json',
  });

  // Written at boot so the Dart client generator always has a fresh spec.
  if (process.env.WRITE_OPENAPI !== 'false') {
    try {
      writeFileSync(
        join(process.cwd(), 'openapi.json'),
        JSON.stringify(document, null, 2),
        'utf8',
      );
    } catch {
      // read-only filesystem in some deployments: not fatal
    }
  }

  return { app, document };
}

async function bootstrap() {
  const { app } = await createApp();
  const port = Number(process.env.PORT ?? 3000);
  // Bind all interfaces by default (the Android emulator reaches the host
  // through one), but let a deployment choose with HOST.
  const host = process.env.HOST ?? '0.0.0.0';
  await app.listen(port, host);
  // eslint-disable-next-line no-console
  console.log(
    `Go-Ye API listening on ${host}:${port} (docs at /docs, spec at /openapi.json)`,
  );
}

if (require.main === module) {
  void bootstrap();
}
