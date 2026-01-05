import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface WebhookEvent {
  table: string;
  type: "INSERT" | "UPDATE" | "DELETE";
  record?: any;
  old_record?: any;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Verify authorization
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization header" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const event: WebhookEvent = await req.json();

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log(`Forwarding webhook event: ${event.table}.${event.type}`);

    // Get active webhook integrations
    const { data: integrations, error: intError } = await supabase
      .from("integration_settings")
      .select("*")
      .eq("is_active", true)
      .eq("integration_type", "webhook");

    if (intError) {
      console.error("Error fetching integrations:", intError);
      throw intError;
    }

    if (!integrations || integrations.length === 0) {
      return new Response(
        JSON.stringify({
          success: true,
          message: "No active webhook integrations found",
          forwarded: 0,
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Transform event to webhook format
    const webhookPayload = {
      event: event.type.toLowerCase(),
      table: event.table,
      timestamp: new Date().toISOString(),
      data: event.record,
      old_data: event.old_record,
    };

    const results: any[] = [];

    // Forward to each configured webhook
    for (const integration of integrations) {
      const webhookUrl = integration.webhook_url || integration.config_json?.webhook_url;

      if (!webhookUrl) {
        console.warn(`Integration ${integration.integration_name} has no webhook URL`);
        continue;
      }

      try {
        const response = await fetch(webhookUrl, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "User-Agent": "CPS-Smart-Central-Webhook/1.0",
            ...(integration.config_json?.headers || {}),
          },
          body: JSON.stringify(webhookPayload),
        });

        const responseText = await response.text();

        // Log webhook delivery
        await supabase.from("system_logs").insert({
          log_level: response.ok ? "info" : "warning",
          category: "webhook",
          action: "webhook_forwarded",
          message: `Webhook forwarded to ${integration.integration_name}: ${response.status}`,
          metadata: {
            integration_id: integration.id,
            webhook_url: webhookUrl,
            status_code: response.status,
            response: responseText.substring(0, 500), // Limit response size
          },
        });

        results.push({
          integration_name: integration.integration_name,
          webhook_url: webhookUrl,
          success: response.ok,
          status_code: response.status,
        });

        console.log(
          `Forwarded to ${integration.integration_name}: ${response.status}`
        );
      } catch (error) {
        console.error(
          `Error forwarding to ${integration.integration_name}:`,
          error
        );

        // Log error
        await supabase.from("system_logs").insert({
          log_level: "error",
          category: "webhook",
          action: "webhook_forward_failed",
          message: `Failed to forward webhook to ${integration.integration_name}`,
          metadata: {
            integration_id: integration.id,
            webhook_url: webhookUrl,
            error: error.message,
          },
        });

        results.push({
          integration_name: integration.integration_name,
          webhook_url: webhookUrl,
          success: false,
          error: error.message,
        });
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: `Forwarded webhook to ${results.length} integration(s)`,
        results,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error forwarding webhook:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to forward webhook",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

