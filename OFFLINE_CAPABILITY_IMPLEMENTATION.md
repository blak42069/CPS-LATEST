# Offline Capability Implementation

## Overview
This document describes the offline capability implementation that allows users to create quotes, invoices, deposit invoices, and add items/products while offline. When internet connectivity is restored, all offline data is automatically synchronized with Supabase.

## Features Implemented

### 1. Offline Storage
- **Local SQLite Database**: Uses `sqflite` package to store data locally when offline
- **Automatic Switching**: Storage provider automatically switches between local and Supabase storage based on connectivity
- **Data Persistence**: All offline data is persisted locally and synced when online

### 2. Document Types Supported
- ✅ Quotes
- ✅ Invoices
- ✅ 60% Deposit Invoices
- ✅ 40% Remaining Invoices
- ✅ Items/Products

### 3. Offline Document Number Generation
- **Offline Counter**: Maintains separate counters for quotes and invoices in local storage
- **Format Consistency**: Maintains the same document number format as online mode
- **Format**: `QT#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]` or `INV#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]`

### 4. PDF Generation Offline
- **Local PDF Generation**: PDFs are generated entirely offline using local resources
- **Local Storage**: PDFs are saved to device storage for offline access
- **Print/Share**: Users can print or share PDFs even when offline

### 5. Automatic Synchronization
- **Connectivity Monitoring**: Monitors network connectivity status
- **Auto-Sync**: Automatically syncs pending data when connectivity is restored
- **Periodic Sync**: Checks for pending sync operations every 5 minutes when online
- **Manual Sync**: Users can manually trigger sync via the offline status indicator

### 6. UI Indicators
- **Offline Status Badge**: Shows current connectivity status
- **Pending Sync Count**: Displays number of items waiting to be synced
- **Manual Sync Button**: Allows users to manually trigger synchronization

## Architecture

### Key Components

1. **ConnectivityService** (`lib/services/connectivity_service.dart`)
   - Monitors network connectivity
   - Provides stream of connectivity status changes
   - Used by storage provider factory to determine which storage to use

2. **LocalStorageProvider** (`lib/services/storage/local_storage_provider.dart`)
   - Implements `StorageProvider` interface
   - Uses SQLite for local data storage
   - Marks records as unsynced for later synchronization

3. **OfflineSyncService** (`lib/services/offline_sync_service.dart`)
   - Handles synchronization of offline data to Supabase
   - Syncs quotes, quote items, and items
   - Automatically triggers when connectivity is restored

4. **StorageProviderFactory** (`lib/services/storage/storage_provider_factory.dart`)
   - Automatically switches between local and Supabase storage
   - Returns local storage when offline, Supabase when online

5. **OfflineDocumentNumberService** (`lib/services/offline_document_number_service.dart`)
   - Generates document numbers offline
   - Maintains local counters for quotes and invoices

6. **OfflineStatusIndicator** (`lib/widgets/offline_status_indicator.dart`)
   - UI widget showing connectivity status
   - Displays pending sync count
   - Provides manual sync trigger

## Usage

### For Users

1. **Creating Documents Offline**
   - Simply create quotes, invoices, or items as normal
   - The app automatically uses local storage when offline
   - Documents are saved locally and will sync when online

2. **Viewing Offline Status**
   - Look for the offline status indicator in the app
   - Red badge = Offline
   - Orange badge with count = Online but has pending syncs

3. **Manual Sync**
   - Tap the refresh icon in the offline status indicator to manually sync
   - Sync happens automatically when connectivity is restored

4. **PDF Generation**
   - PDFs can be generated and saved offline
   - PDFs are stored locally and can be accessed even when offline
   - Use the print/share functionality as normal

### For Developers

1. **Adding Offline Status Indicator to Screens**
   ```dart
   import 'package:cps_quote_invoice/widgets/offline_status_indicator.dart';
   
   // In your widget's build method:
   OfflineStatusIndicator()
   ```

2. **Checking Connectivity**
   ```dart
   final connectivityService = ConnectivityService();
   await connectivityService.initialize();
   if (connectivityService.isOnline) {
     // Online operations
   } else {
     // Offline operations
   }
   ```

3. **Manual Sync Trigger**
   ```dart
   final syncService = OfflineSyncService();
   await syncService.syncPendingData();
   ```

## Database Schema (Local)

The local SQLite database includes the following tables:

- **quotes**: Stores quote/invoice data
- **quote_items**: Stores quote item data
- **items**: Stores product/item data
- **sync_queue**: (Reserved for future use)

All tables include a `synced` column (0 = not synced, 1 = synced) to track synchronization status.

## Synchronization Process

1. **When Offline**
   - All create/update operations are saved to local SQLite database
   - Records are marked with `synced = 0`

2. **When Online**
   - Connectivity service detects online status
   - Offline sync service automatically starts
   - For each unsynced record:
     - Check if record exists in Supabase
     - If exists: Update
     - If not exists: Insert
     - Mark as synced in local database

3. **Conflict Resolution**
   - Currently uses "last write wins" strategy
   - Future enhancement: Add conflict resolution UI

## Dependencies Added

- `sqflite: ^2.3.0` - SQLite database for local storage
- `connectivity_plus: ^6.0.0` - Network connectivity monitoring

## Testing

### Testing Offline Mode

1. **Enable Airplane Mode** or disconnect from network
2. **Create a quote/invoice/item** - Should work normally
3. **Generate PDF** - Should work offline
4. **Reconnect to network** - Data should sync automatically

### Testing Sync

1. **Create documents offline**
2. **Check pending sync count** in status indicator
3. **Reconnect to network** or **manually trigger sync**
4. **Verify data appears in Supabase**

## Limitations

1. **Document Number Conflicts**: If multiple users create documents offline with the same counter, there may be conflicts when syncing. The system will handle this by updating existing records.

2. **Real-time Updates**: Real-time updates from other users are not available when offline.

3. **Complex Queries**: Some complex queries that require server-side processing may not work offline.

4. **File Uploads**: Large file uploads (images, etc.) are queued but not uploaded until online.

## Future Enhancements

1. **Conflict Resolution UI**: Add UI for resolving sync conflicts
2. **Selective Sync**: Allow users to choose which items to sync
3. **Sync Progress Indicator**: Show detailed sync progress
4. **Offline Data Management**: Allow users to view/manage offline data
5. **Background Sync**: Sync in background even when app is closed

## Troubleshooting

### Data Not Syncing

1. Check connectivity status
2. Manually trigger sync via status indicator
3. Check logs for sync errors
4. Verify Supabase connection is working

### PDF Not Saving

1. Check device storage permissions
2. Verify sufficient storage space
3. Check logs for file system errors

### Document Numbers Not Generating

1. Verify offline document number service is initialized
2. Check local storage for counter values
3. Reset counters if needed (admin function)

## Notes

- All offline operations are transparent to the user
- The app automatically handles switching between online/offline modes
- Data integrity is maintained through proper transaction handling
- PDF generation uses only local resources and works completely offline

