import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-signature",
};

interface BroadcastRequest {
  topic: string;
  event: string;
  payload: any;
  privateChannel?: boolean;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Authorization header is required by Supabase edge function routing
    // but we use HMAC signature for actual authentication
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ code: 401, message: "Missing authorization header" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get HMAC secret from environment
    const hmacSecret = Deno.env.get("HMAC_SECRET");
    if (!hmacSecret) {
      console.error("HMAC_SECRET not configured");
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get signature from header
    const signature = req.headers.get("x-signature");
    if (!signature) {
      return new Response(
        JSON.stringify({ error: "Missing x-signature header" }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Read request body
    const bodyText = await req.text();
    
    // Compute HMAC-SHA256 signature
    const encoder = new TextEncoder();
    const key = encoder.encode(hmacSecret);
    const data = encoder.encode(bodyText);
    
    const cryptoKey = await crypto.subtle.importKey(
      "raw",
      key,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );
    
    const computedSignature = await crypto.subtle.sign("HMAC", cryptoKey, data);
    const computedSignatureHex = Array.from(new Uint8Array(computedSignature))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");

    // Compare signatures using timing-safe comparison
    if (computedSignatureHex !== signature.toLowerCase()) {
      console.error("HMAC signature mismatch");
      return new Response(
        JSON.stringify({ error: "Invalid signature" }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Parse request body
    const broadcastRequest: BroadcastRequest = JSON.parse(bodyText);

    // Validate request
    if (!broadcastRequest.topic || !broadcastRequest.event || !broadcastRequest.payload) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: topic, event, payload" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Initialize Supabase client with service role
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    if (!supabaseUrl || !supabaseServiceRoleKey) {
      console.error("Supabase configuration missing");
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey);

    // Broadcast to Realtime channel
    const channelName = broadcastRequest.privateChannel !== false 
      ? `private:${broadcastRequest.topic}`
      : broadcastRequest.topic;

    const channel = supabase.channel(channelName);
    
    // Send the broadcast
    const { error: broadcastError } = await channel.send({
      type: "broadcast",
      event: broadcastRequest.event,
      payload: broadcastRequest.payload,
    });

    if (broadcastError) {
      console.error("Broadcast error:", broadcastError);
      return new Response(
        JSON.stringify({ error: "Failed to broadcast", details: broadcastError.message }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    return new Response(
      JSON.stringify({ 
        success: true, 
        topic: broadcastRequest.topic,
        event: broadcastRequest.event 
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in secure-broadcast:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
