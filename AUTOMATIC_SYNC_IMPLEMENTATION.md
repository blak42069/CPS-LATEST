# Automatic Sync Implementation

## Overview
The app now automatically synchronizes all pending offline data to Supabase when connectivity is restored. This happens seamlessly in the background without requiring any user intervention.

## How Automatic Sync Works

### 1. Connectivity Monitoring
- The `ConnectivityService` continuously monitors network connectivity
- Detects when the device goes offline or comes back online
- Broadcasts connectivity status changes to all listeners

### 2. Automatic Sync Triggers

The sync service automatically triggers in the following scenarios:

#### a) **When Connectivity is Restored**
- Listens to connectivity changes via stream
- When connection is restored, waits 2 seconds for connection stability
- Automatically starts syncing all pending data
- Logs: `"Connection restored, starting sync in 2 seconds..."`

#### b) **On App Initialization**
- When app starts, checks if online
- If online and there's pending data, syncs automatically
- Waits 2 seconds after app initialization to ensure everything is ready
- Logs: `"Initial connectivity check: online, checking for pending sync..."`

#### c) **When App Resumes from Background**
- Detects when app comes to foreground
- Automatically checks for pending data and syncs if online
- Uses `WidgetsBindingObserver` to detect app lifecycle changes
- Logs: `"App resumed, checking for pending sync..."`

#### d) **Periodic Background Sync**
- Runs every 2 minutes when online
- Checks for any pending data that might have been missed
- Ensures data is synced even if other triggers didn't fire
- Logs: `"Periodic sync check: online, syncing pending data..."`

### 3. Sync Process

When sync is triggered:

1. **Pre-flight Checks**:
   - Verifies sync is not already in progress
   - Double-checks connectivity status
   - Counts pending items to sync
   - Verifies Supabase provider is available

2. **Data Synchronization**:
   - Syncs quotes (creates or updates)
   - Syncs quote items (creates or updates)
   - Syncs items/products (creates or updates)

3. **Post-Sync Verification**:
   - Marks successfully synced items
   - Logs completion status
   - Reports any remaining items (for retry)

### 4. Error Handling

- **Connection Lost During Sync**: Sync stops gracefully, will retry on next trigger
- **Supabase Unavailable**: Logs warning, will retry on next trigger
- **Individual Item Errors**: Logs error but continues with other items
- **No Pending Data**: Logs and exits early (no unnecessary work)

## Implementation Details

### Files Modified

1. **`lib/services/offline_sync_service.dart`**
   - Enhanced `initialize()` to check initial connectivity
   - Added delay after connectivity restoration for stability
   - Reduced periodic sync interval from 5 to 2 minutes
   - Enhanced `syncPendingData()` with better error handling and verification

2. **`lib/widgets/app_lifecycle_handler.dart`** (NEW)
   - Detects app lifecycle changes
   - Triggers sync when app resumes from background
   - Wraps the app to monitor lifecycle events

3. **`lib/main.dart`**
   - Wrapped app with `AppLifecycleSyncHandler` to enable lifecycle monitoring

## User Experience

### Transparent Operation
- Sync happens automatically in the background
- No user intervention required
- Users can continue using the app while sync is in progress

### Visual Feedback
- Offline status indicator shows pending sync count
- Status updates automatically as items are synced
- Manual sync button available if needed

### Reliability
- Multiple trigger points ensure sync happens
- Retry logic handles temporary failures
- Periodic checks catch any missed syncs

## Logging

All sync operations are logged for debugging:

- **Info**: Normal sync operations, connectivity changes
- **Debug**: Periodic checks, no pending data
- **Warning**: Supabase unavailable, remaining items after sync
- **Error**: Sync failures, individual item errors

## Testing

### Test Scenarios

1. **Connectivity Restoration**:
   - Create data offline
   - Reconnect to internet
   - Verify automatic sync within 2 seconds

2. **App Resume**:
   - Create data offline
   - Put app in background
   - Reconnect to internet
   - Resume app
   - Verify automatic sync

3. **App Startup**:
   - Create data offline
   - Close app
   - Reconnect to internet
   - Open app
   - Verify automatic sync within 2 seconds

4. **Periodic Sync**:
   - Create data offline
   - Reconnect to internet
   - Wait 2 minutes
   - Verify periodic sync runs

## Performance Considerations

- **Non-blocking**: Sync runs in background, doesn't block UI
- **Efficient**: Only syncs when there's pending data
- **Smart Delays**: 2-second delays ensure connection stability
- **Batch Operations**: Processes multiple items efficiently

## Future Enhancements

Potential improvements:
- Progress indicator for large syncs
- Sync queue prioritization
- Conflict resolution UI
- Background sync even when app is closed (platform-specific)

