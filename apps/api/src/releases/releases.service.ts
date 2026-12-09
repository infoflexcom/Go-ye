import { Injectable, Logger } from '@nestjs/common';
import { UpdateCheckModel } from '../common/api-models';
import { Platform } from './releases.controller';

interface Release {
  platform: Platform;
  version: string;
  build: number;
  url: string;
  notes: string;
  /** Below this, the app must refuse to continue until updated. */
  minimumVersion: string;
  publishedAt: string;
  /**
   * Null, not 0, when no installer size was published: a client that reads 0 as
   * "zero bytes promised" would reject every real download.
   */
  sizeBytes: number | null;
  /** Null when no hash was published — the client then refuses to run anything. */
  sha256: string | null;
}

/**
 * The release catalogue.
 *
 * A hard-coded table, not a database row, and that is a deliberate Phase 6
 * choice (D-47): the number of releases is small, changing it is a deploy, and a
 * table would need an admin screen, a permission and an audit trail to be safe.
 * It is read from the environment when provided (`RELEASE_<PLATFORM>_VERSION`
 * and friends) so a rollout can bump the store URL without a rebuild, and falls
 * back to the values below.
 *
 * The `sha256` is the point of this endpoint for Windows: the installer is
 * downloaded over the internet and run with the user's privileges, and a
 * download that was tampered with is otherwise invisible. The app checks it
 * before running the file, and `tools/verify_installer.py` checks the same hash
 * at build time so the published value cannot drift from the artefact.
 */
@Injectable()
export class ReleasesService {
  private readonly logger = new Logger('Releases');

  /** Parses `1.2.3` into a comparable array. Missing parts are zeros. */
  private static parts(version: string): number[] {
    return version
      .split(/[.+-]/)
      .slice(0, 3)
      .map((p) => {
        const n = Number(p);
        return Number.isFinite(n) ? n : 0;
      })
      .concat([0, 0, 0])
      .slice(0, 3);
  }

  static isNewer(candidate: string, current: string): boolean {
    const a = ReleasesService.parts(candidate);
    const b = ReleasesService.parts(current);
    for (let i = 0; i < 3; i += 1) {
      if (a[i] > b[i]) return true;
      if (a[i] < b[i]) return false;
    }
    return false;
  }

  private release(platform: Platform): Release {
    const env = process.env;
    if (platform === 'android') {
      return {
        platform,
        version: env.RELEASE_ANDROID_VERSION ?? '0.5.0',
        build: Number(env.RELEASE_ANDROID_BUILD ?? 5),
        url:
          env.RELEASE_ANDROID_URL ??
          'https://play.google.com/store/apps/details?id=com.infoflex.goye',
        notes:
          env.RELEASE_ANDROID_NOTES ??
          'Pilot release: offline sync fixes and low-end layout.',
        minimumVersion: env.RELEASE_ANDROID_MINIMUM ?? '0.4.0',
        publishedAt: env.RELEASE_ANDROID_DATE ?? '2026-12-01T00:00:00Z',
        sizeBytes: null,
        sha256: null,
      };
    }
    if (platform === 'ios') {
      return {
        platform,
        version: env.RELEASE_IOS_VERSION ?? '0.5.0',
        build: Number(env.RELEASE_IOS_BUILD ?? 5),
        url: env.RELEASE_IOS_URL ?? 'https://testflight.apple.com/join/goye',
        notes: env.RELEASE_IOS_NOTES ?? 'Pilot release.',
        minimumVersion: env.RELEASE_IOS_MINIMUM ?? '0.4.0',
        publishedAt: env.RELEASE_IOS_DATE ?? '2026-12-01T00:00:00Z',
        sizeBytes: null,
        sha256: null,
      };
    }
    return {
      platform,
      version: env.RELEASE_WINDOWS_VERSION ?? '0.5.0',
      build: Number(env.RELEASE_WINDOWS_BUILD ?? 5),
      url:
        env.RELEASE_WINDOWS_URL ??
        'https://downloads.goye.ng/GoYe-Setup-0.5.0.exe',
      notes:
        env.RELEASE_WINDOWS_NOTES ?? 'Pilot release for the desktop office.',
      minimumVersion: env.RELEASE_WINDOWS_MINIMUM ?? '0.4.0',
      publishedAt: env.RELEASE_WINDOWS_DATE ?? '2026-12-01T00:00:00Z',
      // An unset size stays null: `Number('') ` is 0, and 0 is a value the app
      // would compare against and refuse.
      sizeBytes: ReleasesService.size(env.RELEASE_WINDOWS_SIZE),
      sha256: env.RELEASE_WINDOWS_SHA256 || null,
    };
  }

  /** The caller's build number, or null when absent or not a number. */
  private static buildNumber(value: string | undefined): number | null {
    if (value === undefined || value.trim() === '') return null;
    const n = Number(value);
    return Number.isInteger(n) && n >= 0 ? n : null;
  }

  /** A positive byte count from the environment, or null. */
  private static size(value: string | undefined): number | null {
    if (value === undefined || value.trim() === '') return null;
    const n = Number(value);
    return Number.isFinite(n) && n > 0 ? Math.floor(n) : null;
  }

  check(platform: Platform, version: string, build?: string): UpdateCheckModel {
    const latest = this.release(platform);
    const available = ReleasesService.isNewer(latest.version, version);
    const minimum = ReleasesService.isNewer(latest.minimumVersion, version);
    if (platform === 'windows' && latest.sha256 === null) {
      // Say it once, at the moment it matters: without a hash the desktop client
      // cannot verify the file it is about to run.
      this.logger.warn(
        'RELEASE_WINDOWS_SHA256 is unset — the updater cannot verify its download',
      );
    }
    return {
      platform,
      latestVersion: latest.version,
      latestBuild: latest.build,
      minimumVersion: latest.minimumVersion,
      updateAvailable: available,
      updateRequired: minimum,
      url: latest.url,
      notes: latest.notes,
      publishedAt: latest.publishedAt,
      sizeBytes: latest.sizeBytes,
      sha256: latest.sha256,
      checkedVersion: version,
      // Echoed as a number, which is what the client compares. A non-numeric
      // `build` query is reported as null rather than as the raw string the
      // client would have to parse.
      checkedBuild: ReleasesService.buildNumber(build),
    };
  }
}
