# Architecture and PHP integration

```mermaid
flowchart TD
  UI[Flutter pages and games] --> State[Riverpod AppController]
  State --> Repo[LocalRepository]
  Repo --> Drift[Drift and SQLite]
  Repo --> Events[Unsynced event queue]
  Future[Future PHP adapter] --> Events
  Future --> Services[Service contracts]
```

`core/catalog.dart` defines games, modes, progression and cosmetics. `features/games/game_logic.dart` holds generated challenges and a language-specific dictionary interface. The gameplay screen owns only the current transient round. A completed session is committed once by ID in a Drift transaction; XP, wallet balance and its ledger entry, daily progress, streak, activity, achievements and events are committed together. Replaying a result ID has no effect.

`core/data/database.dart` defines schema v5, with additive migrations from v1/v2/v3/v4. Never delete users' database as an upgrade strategy. The wallet has a `CHECK(amount >= 0)` balance and a signed ledger. Purchase checks and debit run in the same transaction. Guest install ID is random, first stored in secure storage when available, with a database fallback. It is not a hardware fingerprint.

`announcements` caches localized title/message, optional HTTPS image/icon, safe primary action, type, priority, active window, display policy, targeting and version bounds. `announcement_receipts` stores show count, first/last seen, read, dismissed, don't-show-again and launch ID. v4→v5 preserves receipts and disables the previously unconditional sample. The only new demo requires an explicit debug flag. `LocalAnnouncementRepository.cacheAnnouncementPayloads()` rejects malformed records while preserving valid cached content; updates never replace receipts. `CachedAnnouncementService` implements `AnnouncementService` locally. Home renders first, then asynchronously checks the cache and presents at most one highest-priority eligible notice per app launch, including after a later cache refresh or Home remount. A future network adapter may refresh the cache in the background without joining startup's critical path.

Eligibility uses locally known platform, language, guest/signed-in state, Free/Premium state, app version and optional future segment. Unknown segments fail closed. Primary routes are limited to `/`, `/games`, `/rewards`, `/shop`, `/profile`; `reward:claim` passes through `AnnouncementService.claimReward`, which denies local grants until PHP verifies them. Local queue events are `announcement_seen`, `announcement_read`, `announcement_dismissed`, `announcement_dont_show_again` and `announcement_action_clicked`.

`events(id, installation_id, event_type, payload_json, created_at, synced)` stores meaningful actions. A future sync worker should send bounded batches, retry with backoff, mark rows synced only after acknowledged IDs, and retain pending rows offline. The PHP endpoint should deduplicate event IDs and distinguish analytics from server-authoritative purchases and leaderboard submissions.

Future contracts are in `core/services.dart`: `AuthService`, `SyncService`, `RemoteConfigService`, `LeaderboardService`, `PurchaseVerificationService`, `AdVerificationService`, `NotificationService`, `RewardedAdService`. The offline implementation never makes network requests. Account linking should upload the existing guest profile and reconcile server state without discarding it. Competitive scores and premium grants require server-side verification. An `AdPolicy` carries frequency and grace settings for later remote configuration.

`core/data/future_api.dart` defines a transport boundary and future endpoint paths, including `GET /api/announcements/active`, but has no HTTP implementation in phase 1. The future PHP adapter should fetch asynchronously, validate records, call `cacheAnnouncementPayloads()` and continue using cached content if the request fails. Suggested PHP tables are `announcements` (content, priority, schedule, targets and policies) and `announcement_interactions` (installation/account ID, announcement ID, event ID, kind and timestamp, unique event ID). The server must authenticate administrative writes and verify reward claims; an announcement payload must never authorize an arbitrary coin/diamond amount. `LocalRepository.pendingEvents()` and `acknowledgeEvents()` expose bounded sync batches. The server should acknowledge individual IDs; marking an entire batch synced after a partial failure would lose actions.

## Database entities

| Table | Purpose |
| --- | --- |
| `profile`, `preferences`, `schema_meta` | Guest identity, UI choices, install ID fallback |
| `balances`, `wallet_transactions` | Atomic virtual currency and audit trail |
| `sessions`, `activity` | Local records, statistics, calendar |
| `missions`, `achievements`, `daily_challenges`, `streak`, `claims` | Progress and idempotent rewards |
| `inventory` | Owned/equipped/favorite cosmetics |
| `events`, `ad_rewards` | Future sync and verified ad-reward lifecycle |
| `announcements`, `announcement_receipts` | Cached announcements and durable display/interaction state |

## Performance notes

No network startup dependency; Drift opens its native SQLite executor off the UI isolate. Catalogs are lightweight constants or lazily generated lists. Long game and shop lists use builders. Session display snapshots cap detailed rows at 20; statistics are SQL aggregates and detailed history is paginated. Gameplay timers are disposed on route exit. Device profiling remains mandatory: measure cold start, frame times, memory, CPU, SQLite query latency, and scroll performance in Flutter DevTools before claiming 60/120 FPS.
