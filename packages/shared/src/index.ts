// Go-Ye shared constants (mirror of docs/MASTER_SPEC.md — Phase 1 foundations only).
// Full domain models arrive in Phase 2/3; this file exists so the monorepo shape is real.

export const ROLES = [
  'ADMIN',
  'COUNTRY_LEADER',
  'REGION_LEADER',
  'PROVINCE_LEADER',
  'ZONE_LEADER',
  'AREA_LEADER',
  'PARISH_PASTOR_ADMIN',
  'SOUL_WINNER',
  'FOLLOWUP_WORKER',
] as const;

export const ORG_LEVELS = [
  'country',
  'region',
  'province',
  'zone',
  'area',
  'parish',
] as const;

export const CONVERT_STAGES = [
  'New Convert',
  "Believers' Class",
  'Baptismal Class',
  'Baptised',
  'Planted in Parish',
] as const;

export const LANGUAGES = ['EN', 'Yoruba', 'Hausa', 'Igbo', 'French', 'Pidgin'] as const;

export const APP_NAME = 'Go-Ye';
export const APP_SUBTITLE = 'RCCG Soul-Winning & Follow-Up Portal';
