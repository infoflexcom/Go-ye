import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { AppModule } from './app.module';
import { DatabaseErrorFilter } from './common/errors';

export async function createApp() {
  const app = await NestFactory.create(AppModule, {
    logger: ['error', 'warn', 'log'],
  });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: { enableImplicitConversion: true },
    }),
  );
  app.useGlobalFilters(new DatabaseErrorFilter());
  app.enableCors({ origin: true, credentials: true });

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
