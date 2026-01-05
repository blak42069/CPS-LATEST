# Quote Approval Workflow Implementation Status

## ✅ Completed

1. **Database Schema** ✅
   - Created `quote_approval_workflow_settings` table
   - Added approval workflow fields to `quotes` table:
     - `approved_by_user_id`
     - `rejected_by_user_id`
     - `rejection_reason`
     - `approved_at`
     - `rejected_at`
     - `resubmitted_at`
     - `resubmission_count`

2. **Permission Model** ✅
   - Removed `bulkEditClients` and `bulkDeleteClients` permissions
   - Kept `mergeClients` permission

3. **Services** ✅
   - Created `QuoteApprovalWorkflowService` for managing workflow settings
   - Updated `QuoteModel` with new approval workflow fields
   - Updated `ModelAdapter` to handle new fields

## ⏳ In Progress / Pending

1. **QuoteService Updates** ⏳
   - Update `approveQuote()` to set approver ID and timestamp
   - Update `rejectQuote()` to require reason and set rejecter ID
   - Add workflow check when creating quotes
   - Enforce restrictions on download/conversion for pending quotes
   - Handle resubmission logic (only original rejecter can approve/reject)

2. **Quote Creation** ⏳
   - Check if workflow is enabled
   - Check if user is an approver
   - Set status to 'pending' if workflow enabled and user is not approver
   - Set status to 'approved' if user is an approver (no approval needed)

3. **Quote Detail Screen** ⏳
   - Hide download button for pending quotes (unless user is approver)
   - Hide convert to invoice buttons for pending quotes (unless user is approver)
   - Show approval status badge
   - Show rejection reason if rejected
   - Allow editing and resubmission if rejected

4. **Notifications** ⏳
   - Send notification to quote creator when approved
   - Send notification to quote creator when rejected (with reason)
   - Send notification to approvers when new quote needs approval

5. **Super Admin UI** ⏳
   - Create screen to enable/disable workflow
   - Create UI to select approvers (admins/super admins)
   - Show current workflow status

6. **Bulk Item Operations** ⏳
   - Add safety check: require export before bulk edit/delete
   - Track export timestamp
   - Warn user if export is older than X hours

7. **Merge Clients** ⏳
   - Implement merge functionality
   - Combine client data
   - Update all quotes referencing merged clients
   - Handle duplicate prevention

## Implementation Notes

### Workflow Logic
- When workflow is enabled:
  - Quotes created by non-approvers → status = 'pending'
  - Quotes created by approvers → status = 'approved' (no approval needed)
  - Pending quotes cannot be downloaded or converted
  - Only approvers can approve/reject
  - If rejected, only the original rejecter can approve/reject on resubmission

### Resubmission Logic
- When a quote is rejected and then edited:
  - Set `resubmitted_at` = now
  - Increment `resubmission_count`
  - Set status back to 'pending'
  - Only the original `rejected_by_user_id` can approve/reject

### Notifications
- Approval: "Your quote [doc_number] has been approved. You can now download and send it to the client."
- Rejection: "Your quote [doc_number] has been rejected. Reason: [reason]. Please edit and resubmit."

