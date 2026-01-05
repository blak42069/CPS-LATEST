import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Verify authorization (should be called by cron service)
    const authHeader = req.headers.get("Authorization");
    const cronSecret = Deno.env.get("CRON_SECRET");

    if (cronSecret && authHeader !== `Bearer ${cronSecret}`) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log("Starting data cleanup...");

    const results: Record<string, any> = {};

    // 1. Archive old audit logs (>1 year)
    try {
      const { data: archivedCount, error: archiveError } = await supabase.rpc(
        "archive_old_audit_logs"
      );

      if (archiveError) {
        console.error("Error archiving audit logs:", archiveError);
        results.audit_logs_archived = { error: archiveError.message };
      } else {
        results.audit_logs_archived = { count: archivedCount || 0 };
        console.log(`Archived ${archivedCount || 0} audit logs`);
      }
    } catch (error) {
      console.error("Error in archive_old_audit_logs:", error);
      results.audit_logs_archived = { error: error.message };
    }

    // 2. Clean up old read notifications (>90 days)
    try {
      const cutoffDate = new Date();
      cutoffDate.setDate(cutoffDate.getDate() - 90);

      const { data: deletedNotifications, error: deleteError } = await supabase
        .from("notifications")
        .delete()
        .eq("is_read", true)
        .lt("created_at", cutoffDate.toISOString())
        .select();

      if (deleteError) {
        console.error("Error deleting old notifications:", deleteError);
        results.notifications_deleted = { error: deleteError.message };
      } else {
        results.notifications_deleted = {
          count: deletedNotifications?.length || 0,
        };
        console.log(
          `Deleted ${deletedNotifications?.length || 0} old read notifications`
        );
      }
    } catch (error) {
      console.error("Error deleting old notifications:", error);
      results.notifications_deleted = { error: error.message };
    }

    // 3. Clean up old system logs (>90 days) - Note: System logs deletion stays manual (Jean Burger only)
    // This is handled by the cleanup_old_system_logs function but requires manual execution
    results.system_logs = {
      note: "System logs cleanup requires manual execution by Jean Burger only",
    };

    // 4. Clean up old pin reset requests (>7 days)
    try {
      const cutoffDate = new Date();
      cutoffDate.setDate(cutoffDate.getDate() - 7);

      const { data: deletedRequests, error: deleteError } = await supabase
        .from("pin_reset_requests")
        .delete()
        .or(
          `status.eq.used,status.eq.expired,created_at.lt.${cutoffDate.toISOString()}`
        )
        .select();

      if (deleteError) {
        console.error("Error deleting old pin reset requests:", deleteError);
        results.pin_reset_requests_deleted = { error: deleteError.message };
      } else {
        results.pin_reset_requests_deleted = {
          count: deletedRequests?.length || 0,
        };
        console.log(
          `Deleted ${deletedRequests?.length || 0} old pin reset requests`
        );
      }
    } catch (error) {
      console.error("Error deleting old pin reset requests:", error);
      results.pin_reset_requests_deleted = { error: error.message };
    }

    // 5. Log cleanup completion
    await supabase.from("system_logs").insert({
      log_level: "info",
      category: "maintenance",
      action: "data_cleanup",
      message: "Automated data cleanup completed",
      metadata: results,
    });

    return new Response(
      JSON.stringify({
        success: true,
        message: "Data cleanup completed",
        results,
        timestamp: new Date().toISOString(),
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in data cleanup:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to perform data cleanup",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

