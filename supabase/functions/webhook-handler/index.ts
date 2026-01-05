import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface SupabaseMailWebhook {
  type: string;
  record?: any;
  old_record?: any;
  table?: string;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const webhook: SupabaseMailWebhook = await req.json();

    console.log("Received Supabase Mail webhook:", webhook.type);

    // Handle different webhook types from Supabase Mail service
    switch (webhook.type) {
      case "email.sent":
        await handleEmailSent(supabase, webhook.record);
        break;

      case "email.delivered":
        await handleEmailDelivered(supabase, webhook.record);
        break;

      case "email.bounced":
        await handleEmailBounced(supabase, webhook.record);
        break;

      case "email.opened":
        await handleEmailOpened(supabase, webhook.record);
        break;

      case "email.clicked":
        await handleEmailClicked(supabase, webhook.record);
        break;

      case "email.complained":
        await handleEmailComplained(supabase, webhook.record);
        break;

      default:
        console.log(`Unhandled webhook type: ${webhook.type}`);
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: "Webhook processed successfully",
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error processing webhook:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to process webhook",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

async function handleEmailSent(supabase: any, record: any) {
  console.log("Email sent:", record);
  // Log email sent event
  await supabase.from("system_logs").insert({
    log_level: "info",
    category: "email",
    action: "email_sent",
    message: `Email sent to ${record.to}`,
    metadata: record,
  });
}

async function handleEmailDelivered(supabase: any, record: any) {
  console.log("Email delivered:", record);
  // Log email delivered event
  await supabase.from("system_logs").insert({
    log_level: "info",
    category: "email",
    action: "email_delivered",
    message: `Email delivered to ${record.to}`,
    metadata: record,
  });
}

async function handleEmailBounced(supabase: any, record: any) {
  console.log("Email bounced:", record);
  // Log email bounced event
  await supabase.from("system_logs").insert({
    log_level: "warning",
    category: "email",
    action: "email_bounced",
    message: `Email bounced for ${record.to}: ${record.reason || "Unknown reason"}`,
    metadata: record,
  });
}

async function handleEmailOpened(supabase: any, record: any) {
  console.log("Email opened:", record);
  // Log email opened event
  await supabase.from("system_logs").insert({
    log_level: "info",
    category: "email",
    action: "email_opened",
    message: `Email opened by ${record.to}`,
    metadata: record,
  });
}

async function handleEmailClicked(supabase: any, record: any) {
  console.log("Email clicked:", record);
  // Log email clicked event
  await supabase.from("system_logs").insert({
    log_level: "info",
    category: "email",
    action: "email_clicked",
    message: `Email link clicked by ${record.to}`,
    metadata: record,
  });
}

async function handleEmailComplained(supabase: any, record: any) {
  console.log("Email complained:", record);
  // Log email complaint
  await supabase.from("system_logs").insert({
    log_level: "warning",
    category: "email",
    action: "email_complained",
    message: `Email complaint from ${record.to}`,
    metadata: record,
  });
}

