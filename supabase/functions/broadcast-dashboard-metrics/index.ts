import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface DashboardMetricsRequest {
  trigger?: string;
  extra?: Record<string, any>;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Initialize Supabase client with service role
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const hmacSecret = Deno.env.get("HMAC_SECRET");

    if (!supabaseUrl || !supabaseServiceRoleKey || !hmacSecret) {
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey);

    // Parse request
    const request: DashboardMetricsRequest = await req.json().catch(() => ({
      trigger: "manual",
      extra: {},
    }));

    // Get dashboard metrics
    const { data: metrics, error: metricsError } = await supabase.rpc(
      "get_admin_dashboard_metrics"
    );

    if (metricsError) {
      console.error("Error fetching metrics:", metricsError);
      return new Response(
        JSON.stringify({ error: "Failed to fetch metrics", details: metricsError.message }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Build payload
    const payload = {
      metrics,
      trigger: request.trigger || "manual",
      timestamp: new Date().toISOString(),
    };

    // Broadcast via secure-broadcast
    const broadcastBody = JSON.stringify({
      topic: "dashboard:admins",
      event: "dashboard.metrics.updated",
      payload,
      privateChannel: true,
    });

    // Compute HMAC signature
    const encoder = new TextEncoder();
    const key = encoder.encode(hmacSecret);
    const data = encoder.encode(broadcastBody);
    
    const cryptoKey = await crypto.subtle.importKey(
      "raw",
      key,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );
    
    const signature = await crypto.subtle.sign("HMAC", cryptoKey, data);
    const signatureHex = Array.from(new Uint8Array(signature))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");

    // Call secure-broadcast
    const broadcastResponse = await fetch(
      `${supabaseUrl}/functions/v1/secure-broadcast`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-signature": signatureHex,
          "Authorization": `Bearer ${supabaseServiceRoleKey}`,
        },
        body: broadcastBody,
      }
    );

    if (!broadcastResponse.ok) {
      const errorText = await broadcastResponse.text();
      console.error("Broadcast failed:", errorText);
      return new Response(
        JSON.stringify({ error: "Failed to broadcast metrics", details: errorText }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    return new Response(
      JSON.stringify({ success: true, metrics }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in broadcast-dashboard-metrics:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
