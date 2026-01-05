# Tooltip System Implementation Summary

## Overview
A comprehensive permission-based tooltip system has been implemented that shows contextual tooltips to users based on their permissions. Tooltips are automatically shown for new permissions and can be toggled on/off by users.

## Features Implemented

### 1. **Permission-Based Tooltips**
- Tooltips are automatically shown for features based on user permissions
- Each permission has a corresponding tooltip message explaining the feature
- Tooltips only show if the user has the required permission

### 2. **New Permission Detection**
- System automatically detects when users receive new permissions
- Tooltips are shown for new permissions that haven't been displayed before
- Tracks which tooltips have been shown to prevent repetition

### 3. **User Control**
- Users can toggle tooltips on/off in User Preferences screen
- Tooltips are enabled by default for first-time users
- After showing tooltips once, they can be re-enabled at any time

### 4. **Automatic Initialization**
- Tooltips are initialized automatically after login
- System checks for new permissions on login
- Background service handles tooltip state management

## Files Created

### Models
- `lib/models/tooltip_state_model.dart` - Model for storing tooltip state per user

### Services
- `lib/services/tooltip_service.dart` - Main service for managing tooltips
- `lib/services/tooltip_initialization_service.dart` - Service for initializing tooltips on login

### Widgets
- `lib/widgets/permission_tooltip.dart` - Widget wrapper for adding tooltips to UI elements

### Utilities
- `lib/utils/tooltip_definitions.dart` - Tooltip messages for all permissions
- `lib/utils/tooltip_usage_example.dart` - Usage examples (commented code)

### Database
- `supabase/migrations/20250121000001_add_tooltip_states_table.sql` - Database migration for tooltip_states table

## Files Modified

### User Preferences
- `lib/screens/user_preferences_screen.dart` - Added tooltip toggle switch in Display tab

### Authentication
- `lib/services/auth_service.dart` - Added tooltip initialization on login

## Database Schema

### tooltip_states Table
```sql
CREATE TABLE tooltip_states (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id),
  shown_tooltip_ids jsonb DEFAULT '[]',
  last_permission_check timestamptz NOT NULL,
  tooltip_shown_dates jsonb DEFAULT '{}',
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  UNIQUE(user_id)
);
```

## Usage

### Basic Usage
Wrap any UI element with `PermissionTooltip`:

```dart
PermissionTooltip(
  userId: currentUser.id,
  requiredPermission: Permission.createQuote,
  child: IconButton(
    icon: Icon(Icons.add),
    onPressed: () {
      // Handle action
    },
  ),
)
```

### With Custom Message
```dart
PermissionTooltip(
  userId: currentUser.id,
  requiredPermission: Permission.editQuote,
  customMessage: 'Click here to edit quotes. You can modify quote details.',
  child: ElevatedButton(
    onPressed: () {},
    child: Text('Edit'),
  ),
)
```

### Getting User ID
The `userId` parameter is required. Get it from AuthService:

```dart
final authService = AuthService();
final user = await authService.getCurrentUser();
final userId = user?.id;
```

## How It Works

1. **On Login**: 
   - `TooltipInitializationService` checks for new permissions
   - Creates tooltip state record if it doesn't exist
   - Compares current permissions with shown tooltips

2. **When Rendering UI**:
   - `PermissionTooltip` widget checks if tooltips are enabled
   - Verifies user has the required permission
   - Checks if tooltip has been shown before
   - Shows tooltip if all conditions are met

3. **After Showing Tooltip**:
   - Tooltip is marked as shown in database
   - Won't show again unless user resets tooltip state

4. **New Permissions**:
   - When user receives new permissions, system detects them
   - Tooltips for new permissions are shown automatically
   - User can see what new features they can access

## User Preferences

Users can control tooltips in **User Preferences > Display Tab**:
- Toggle "Show Tooltips" switch to enable/disable
- Setting is stored in `user_preferences.custom_preferences.tooltips_enabled`
- Default: Enabled (true)

## Tooltip Messages

All tooltip messages are defined in `lib/utils/tooltip_definitions.dart`:
- Each permission has a descriptive tooltip message
- Messages explain what the feature does
- Custom messages can override default messages

## Migration

To apply the database migration:

1. The migration file is located at:
   `supabase/migrations/20250121000001_add_tooltip_states_table.sql`

2. Apply using Supabase MCP or manually:
   ```sql
   -- Run the migration SQL
   ```

3. The migration creates:
   - `tooltip_states` table
   - Indexes for performance
   - RLS policies for security
   - Trigger for auto-updating `updated_at`

## Testing

To test the tooltip system:

1. **First-time user**: Tooltips should show for all permissions
2. **Existing user**: Tooltips should show only for new permissions
3. **Toggle off**: Disable tooltips in preferences, they should stop showing
4. **Toggle on**: Re-enable tooltips, they should show again
5. **New permissions**: Grant new permissions, tooltips should appear

## Future Enhancements

Potential improvements:
- Tooltip positioning customization
- Tooltip animation options
- Tooltip themes/styling
- Tooltip analytics/tracking
- Batch tooltip display for multiple new permissions
- Tooltip tutorials/walkthroughs

## Notes

- Tooltips use Flutter's built-in `Tooltip` widget
- Tooltip state is stored per user in database
- Tooltips respect user preferences
- System is non-blocking (doesn't slow down login)
- All operations are logged for debugging

