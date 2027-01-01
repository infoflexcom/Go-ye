import { serviceAccountTokenProvider } from './fcm-auth';
import { Global, Logger, Module } from '@nestjs/common';
import { DbService } from '../db/db.service';
import { FcmPushChannel } from './channels/whatsapp-push-email.channel';
import { SmtpEmailChannel } from './channels/whatsapp-push-email.channel';
import { WhatsAppCloudChannel } from './channels/whatsapp-push-email.channel';
import { TermiiSmsChannel, TwilioSmsChannel } from './channels/sms.channel';
import { MessageChannel, MockMessageChannel } from './message-channel';
import { MessageQuotaService } from './message-quota.service';
import { MessagingService } from './messaging.service';
import { NotificationsController } from './notifications.controller';
import { sendMailViaSmtp } from './smtp-transport';

/**
 * Chooses a backend per channel from configuration.
 *
 * The rule throughout Phase 4: a channel with no vendor configured is MOCKED,
 * not disabled, so dev and CI keep working with zero credentials; and a channel
 * *asked* for but not fully configured logs one clear warning and stays mocked
 * rather than silently sending nothing (a login code that never arrives because
 * TERMII_API_KEY was spelled wrong is the failure mode to avoid).
 */
export function buildChannels(
  env: NodeJS.ProcessEnv = process.env,
  logger: Logger = new Logger('MessageChannels'),
): Map<'sms' | 'whatsapp' | 'push' | 'email', MessageChannel> {
  const channels = new Map<
    'sms' | 'whatsapp' | 'push' | 'email',
    MessageChannel
  >();

  // ---------------------------------------------------------------- SMS
  const sms = (env.SMS_PROVIDER ?? 'mock').toLowerCase();
  if (sms === 'termii' && env.TERMII_API_KEY) {
    channels.set(
      'sms',
      new TermiiSmsChannel(env.TERMII_API_KEY, env.TERMII_SENDER_ID ?? 'GoYe'),
    );
  } else if (
    sms === 'twilio' &&
    env.TWILIO_ACCOUNT_SID &&
    env.TWILIO_AUTH_TOKEN
  ) {
    channels.set(
      'sms',
      new TwilioSmsChannel(
        env.TWILIO_ACCOUNT_SID,
        env.TWILIO_AUTH_TOKEN,
        env.TWILIO_FROM ?? '+10000000000',
      ),
    );
  } else {
    if (sms !== 'mock') {
      logger.warn(
        `SMS_PROVIDER=${sms} is missing credentials; falling back to the mock provider`,
      );
    }
    channels.set('sms', new MockMessageChannel('sms'));
  }

  // ------------------------------------------------------------ WhatsApp
  const whatsapp = (env.WHATSAPP_PROVIDER ?? 'mock').toLowerCase();
  if (whatsapp === 'meta' && env.WHATSAPP_TOKEN && env.WHATSAPP_PHONE_ID) {
    channels.set(
      'whatsapp',
      new WhatsAppCloudChannel(env.WHATSAPP_TOKEN, env.WHATSAPP_PHONE_ID),
    );
  } else {
    if (whatsapp !== 'mock') {
      logger.warn(
        `WHATSAPP_PROVIDER=${whatsapp} is missing credentials; falling back to the mock provider`,
      );
    }
    channels.set('whatsapp', new MockMessageChannel('whatsapp'));
  }

  // ---------------------------------------------------------------- push
  const push = (env.PUSH_PROVIDER ?? 'mock').toLowerCase();
  // Credentials, in order of preference: a service account (production: Go-Ye
  // mints its own short-lived token), then a static token (CI only). Neither
  // present means the mock: a mock never counts as delivered.
  const serviceAccount =
    env.FCM_CLIENT_EMAIL && env.FCM_PRIVATE_KEY
      ? { clientEmail: env.FCM_CLIENT_EMAIL, privateKey: env.FCM_PRIVATE_KEY }
      : null;
  if (
    push === 'fcm' &&
    env.FCM_PROJECT_ID &&
    (serviceAccount || env.FCM_ACCESS_TOKEN)
  ) {
    const tokenProvider = serviceAccount
      ? serviceAccountTokenProvider(serviceAccount)
      : async () => {
          const token = env.FCM_ACCESS_TOKEN;
          if (!token) throw new Error('FCM_ACCESS_TOKEN not set');
          return token;
        };
    channels.set('push', new FcmPushChannel(env.FCM_PROJECT_ID, tokenProvider));
  } else {
    if (push !== 'mock') {
      logger.warn(
        `PUSH_PROVIDER=${push} is missing credentials; falling back to the mock provider`,
      );
    }
    channels.set('push', new MockMessageChannel('push'));
  }

  // --------------------------------------------------------------- email
  const email = (env.EMAIL_PROVIDER ?? 'mock').toLowerCase();
  if (email === 'smtp' && env.SMTP_URL) {
    channels.set(
      'email',
      new SmtpEmailChannel(
        env.SMTP_URL,
        env.SMTP_FROM ?? 'no-reply@goye.app',
        (env) => sendMailViaSmtp(env),
      ),
    );
  } else {
    if (email !== 'mock') {
      logger.warn(
        `EMAIL_PROVIDER=${email} is missing credentials; falling back to the mock provider`,
      );
    }
    channels.set('email', new MockMessageChannel('email'));
  }

  return channels;
}

const CHANNELS = 'MESSAGE_CHANNELS';

@Global()
@Module({
  providers: [
    {
      provide: CHANNELS,
      useFactory: () => buildChannels(),
    },
    MessageQuotaService,
    {
      // Same channel instances the CHANNELS provider holds: a test that inspects
      // the mock channel must see the messages the app actually sent.
      provide: MessagingService,
      useFactory: (
        db: DbService,
        quota: MessageQuotaService,
        channels: Map<'sms' | 'whatsapp' | 'push' | 'email', MessageChannel>,
      ) => new MessagingService(db, quota, channels),
      inject: [DbService, MessageQuotaService, CHANNELS],
    },
  ],
  controllers: [NotificationsController],
  exports: [MessagingService, MessageQuotaService, CHANNELS],
})
export class IntegrationsModule {}
