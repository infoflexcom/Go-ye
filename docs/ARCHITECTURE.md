# Go-Ye — Architecture

Source of truth: `docs/MASTER_SPEC.md`. Phase 1 documents the target architecture; Phase 2 implements the backend.

## 1. System architecture

```mermaid
flowchart TB
    subgraph Clients["ONE Flutter project (apps/mobile_desktop)"]
        A["Android .aab<br/>Google Play"]
        I["iPhone .ipa<br/>App Store / TestFlight"]
        W["Windows .exe<br/>GoYe-Setup + portable"]
        A --> S["Flutter app<br/>Riverpod + go_router<br/>drift + SQLCipher + sync queue"]
        I --> S
        W --> S
    end
    S <-->|"REST + OpenAPI, JWT<br/>offline-first sync"| API["NestJS API (apps/api)<br/>TypeScript"]
    API --> PG[("PostgreSQL<br/>ltree + RLS")]
    API --> RD[("Redis + BullMQ<br/>jobs / reminders")]
    API --> S3[("S3-compatible storage<br/>tract media")]
    API --> FCM["FCM push"]
    API --> SMS["SMS: Twilio / Termii"]
    API --> WA["WhatsApp share links"]
    API --> SEN["Sentry<br/>monitoring (no PII)"]
    GH["GitHub Actions CI<br/>iOS via Codemagic/macOS runner"] -.->|"lint/test/build"| API
    GH -.->|"build"| A
    GH -.->|"build"| I
    GH -.->|"build"| W
```

## 2. Church hierarchy (ltree)

```mermaid
flowchart TB
    ADM["Admin (HQ)<br/>global role, not an org unit"]
    ADM --> C["Country"]
    C --> R["Region"]
    R --> P["Province"]
    P --> Z["Zone"]
    Z --> AR["Area"]
    AR --> PA["Parish"]
    PA --> SW["Soul-Winner / Follow-Up Worker<br/>(users in a unit)"]
```

Each `org_units` row stores `parent_id` (exactly one level above) and `path` (ltree). A user sees records whose unit path equals or descends from their own unit's path (`path <@ user_unit.path`).

## 3. ERD (target schema)

```mermaid
erDiagram
    org_units ||--o{ org_units : "parent_id (one level above)"
    org_units ||--o{ users : "org_unit_id (null only for Admin)"
    org_units ||--o{ converts : "owner_org_unit_id (any of six levels)"
    org_units ||--o{ members : "org_unit_id"
    users ||--o{ converts : "registered_by_user_id"
    users ||--o{ converts : "assigned_followup_user_id"
    org_units ||--o{ converts : "assigned_parish_id"
    converts ||--o{ followup_tasks : "convert_id"
    converts ||--o{ followup_logs : "convert_id"
    converts ||--o{ stage_history : "convert_id"
    converts ||--o{ members : "promoted_from_convert_id"
    users ||--o{ followup_tasks : "assigned_user_id"
    users ||--o{ followup_logs : "logged_by_user_id"
    tracts ||--o{ tract_shares : "tract_id"
    users ||--o{ tract_shares : "shared_by_user_id"
    org_units ||--o{ unit_stats : "unit_id"
    users ||--o{ audit_logs : "actor_user_id"

    org_units {
        uuid id PK
        uuid parent_id FK
        string level "country|region|province|zone|area|parish"
        string name
        string code
        ltree path "GiST index"
        string address
        float lat
        float lng
        string leader_name
        string leader_phone
        boolean is_active
    }
    users {
        uuid id PK
        string name
        string phone "unique"
        string email
        string role "ADMIN|COUNTRY_LEADER|...|FOLLOWUP_WORKER"
        uuid org_unit_id FK "null only for Admin"
        string language
        boolean is_active
    }
    converts {
        uuid id PK
        string full_name
        string phone
        string gender
        string age_range
        string address
        date decision_date
        string language
        boolean consent_given "REQUIRED true"
        timestamptz consent_timestamp
        uuid registered_by_user_id FK
        uuid owner_org_unit_id FK
        uuid assigned_parish_id FK
        uuid assigned_followup_user_id FK
        string stage "New Convert|Believers Class|Baptismal Class|Baptised|Planted"
        string status
        uuid client_uuid "offline idempotency"
        timestamptz created_at
        timestamptz updated_at
    }
    members {
        uuid id PK
        string full_name
        string phone
        string email
        string gender
        date date_of_birth
        string address
        string marital_status
        string department
        date date_joined
        boolean is_active
        uuid org_unit_id FK
        uuid promoted_from_convert_id FK
        uuid client_uuid
        timestamptz created_at
        timestamptz updated_at
    }
    followup_tasks {
        uuid id PK
        uuid convert_id FK
        uuid assigned_user_id FK
        string kind "call|pray|visit|weekly"
        timestamptz due_at
        string status "pending|done|overdue|escalated"
        string outcome
    }
    followup_logs {
        uuid id PK
        uuid convert_id FK
        uuid logged_by_user_id FK
        string outcome
        timestamptz created_at
    }
    stage_history {
        uuid id PK
        uuid convert_id FK
        string from_stage
        string to_stage
        uuid changed_by_user_id FK
        timestamptz created_at
    }
    tracts {
        uuid id PK
        string title
        string language "EN|Yoruba|Hausa|Igbo|French|Pidgin"
        string media_type "video|slides|text"
        string media_url
        boolean is_active
    }
    tract_shares {
        uuid id PK
        uuid tract_id FK
        uuid shared_by_user_id FK
        string channel "whatsapp|sms"
        string trackable_link
        timestamptz created_at
    }
    audit_logs {
        uuid id PK
        uuid actor_user_id FK
        string action
        jsonb details "no personal data"
        timestamptz created_at
    }
    sync_events {
        uuid id PK
        uuid client_uuid
        string entity
        string payload_hash
        timestamptz created_at
    }
    unit_stats {
        uuid unit_id PK
        int direct_converts
        int total_converts
        int direct_members
        int total_members
        jsonb by_stage
        timestamptz refreshed_at
    }
```

Indexes: GiST on `org_units.path`; B-tree on `converts.owner_org_unit_id`, `members.org_unit_id`, `stage`, `created_at`. Partitioning of `converts` by country is planned. `unit_stats` is refreshed incrementally + by background job.
