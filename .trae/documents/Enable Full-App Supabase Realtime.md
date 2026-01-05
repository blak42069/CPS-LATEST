## Current State
- Supabase client initialized across Flutter services and pages using Supabase.instance.client; env managed in [supabase_config.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/utils/supabase_config.dart).
- Realtime already used for chat and conversations via `from(...).stream` and channel broadcasts: [chat_page.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/pages/chat_page.dart), [conversations_page.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/pages/conversations_page.dart).
- Central realtime infra exists: [realtime_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_service.dart), [realtime_channel_manager.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_channel_manager.dart), [realtime_manager.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_manager.dart).
- Several services use one-off selects/RPC without realtime: [system_log_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/system_log_service.dart), [user_request_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/user_request_service.dart), [integration_settings_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/integration_settings_service.dart), [permission_system_setup_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/permission_system_setup_service.dart).

## Goal
- Make every user-facing data flow realtime: sending/receiving messages, notifications, product/inventory updates, dashboards, user requests, logs, and presence — all driven by Supabase Realtime (postgres_changes and/or channels).

## Architecture Changes
- Standardize on two mechanisms:
  - Postgres changes streams via `supabase.from('<table>').stream(primaryKey: ['id'])` for tables where RLS allows SELECT.
  - Channel broadcasts (secure, per-user/per-topic) for push-style notifications and cross-table events.
- Centralize subscriptions in a reusable data layer and expose typed Streams to UI.

## Data Layer Implementation
- Create/extend a RealtimeRepository (or enrich [realtime_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_service.dart)) to provide:
  - Users: `usersStream()`
  - Conversations: existing
  - Messages: existing
  - Notifications: `notificationsStream(userId)` combining postgres_changes for `notifications` table and channel `notifications:user:{id}`
  - Inventory/Products: `itemsStream()` or `productsStream()` from table used for products
  - User Requests (approvals): `userRequestsStream()` filtered by status
  - System Logs: `systemLogsStream({filters})`
- Each stream uses `from(table).stream(primaryKey: ['id']).eq(...).order(...)` as needed; wrap mapping into domain models.

## UI Layer Migration
- Replace one-off fetches with `StreamBuilder` where data must live-update:
  - Logs pages/widgets → consume `systemLogsStream()`.
  - Admin dashboards → consume `itemsStream()` and `userRequestsStream()`.
  - Notifications UI (badge/toast) → subscribe to `notificationsStream(userId)` via app-wide provider.
- Keep true setup-only flows (e.g., table creation in [integration_settings_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/integration_settings_service.dart), [permission_system_setup_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/permission_system_setup_service.dart)) as one-off RPC.

## Channel Strategy
- Continue using channels for push notifications and chat delivery:
  - Per-user: `notifications:user:{user_id}`, `private:user:{user_id}`.
  - Per-conversation: `messages_{chat_id}`.
- Ensure [realtime_channel_manager.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_channel_manager.dart) exposes a single subscription API; integrate with a global notifier to update app badges and toasts.

## Supabase Configuration
- Enable Realtime (replication) for core tables in Supabase → Database → Replication:
  - users, conversations, messages, notifications, items/products, system_logs, user_requests.
- Review RLS policies to allow SELECT/streaming for authorized users only:
  - Users see only their own conversations/messages/notifications.
  - Inventory/products readable to permitted roles.
  - Logs readable to admins.
- Confirm Edge Functions continue broadcasting on mutations: inventory, permissions, chat send, etc. ([inventory-mutate](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/supabase/functions/inventory-mutate/index.ts), [send-message](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/supabase/functions/send-message/index.ts)).

## Performance & Reliability
- Use fine-grained filters on streams (`eq`, `in`, `order`) to minimize payloads.
- Debounce/merge rapid events in client streams where needed.
- Auto-reconnect channels and streams on auth/session changes in [realtime_manager.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_manager.dart).

## Implementation Targets (files to update)
- Data: [realtime_service.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_service.dart) (add typed streams), possibly new `realtime_repository.dart`.
- Notifications: [realtime_channel_manager.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/services/realtime_channel_manager.dart) (unified API), app notifier/provider.
- UI: pages/widgets consuming logs, inventory, requests; convert to StreamBuilder patterns.
- Config: confirm [supabase_config.dart](file:///c:/Users/Admin/Documents/LATEST/CPS%20APP%20WITH%20TRAE/lib/utils/supabase_config.dart) holds table names and is reused consistently.

## Verification Plan
- Messages: open two sessions; send; verify instant receipt and read-flag updates.
- Notifications: trigger inventory change; verify badge/toast updates in realtime.
- Products: mutate items/products; verify lists auto-update without manual refresh.
- User requests: submit/approve; verify admin view updates live.
- Logs: perform actions; verify system logs stream reflects entries live.
- Presence: user online/offline reflects in chat header consistently.

## Rollout
- Implement streams and channel subscriptions incrementally per module; verify each with test scenarios.
- After all modules switched to realtime, remove redundant manual refresh/fetch code paths.

Would you like me to apply these changes now and run the verification steps?