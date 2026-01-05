import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface RequestAccessRequest {
  first_name: string;
  last_name: string;
  email: string;
  phone?: string;
  pin: string;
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
    const request: RequestAccessRequest = await req.json();

    // Validate request
    if (!request.first_name || !request.last_name || !request.email || !request.pin) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: first_name, last_name, email, pin" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Validate PIN (4 digits)
    if (!/^\d{4}$/.test(request.pin)) {
      return new Response(
        JSON.stringify({ error: "PIN must be 4 digits" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Validate email format
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(request.email)) {
      return new Response(
        JSON.stringify({ error: "Invalid email format" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Insert into user_requests table
    const { data: requestData, error: insertError } = await supabase
      .from("user_requests")
      .insert({
        first_name: request.first_name,
        last_name: request.last_name,
        email: request.email,
        phone: request.phone || null,
        pin: request.pin,
        status: "pending",
        request_date: new Date().toISOString(),
      })
      .select()
      .single();

    if (insertError) {
      console.error("Error inserting request:", insertError);
      return new Response(
        JSON.stringify({ error: "Failed to submit request", details: insertError.message }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get all admin users
    const { data: admins, error: adminsError } = await supabase
      .from("users")
      .select("id, first_name, last_name, email, phone, is_admin")
      .eq("is_admin", true)
      .eq("is_active", true);

    if (adminsError) {
      console.error("Error fetching admins:", adminsError);
      // Continue even if we can't fetch admins - request is still created
    }

    // Create notifications for all admins
    if (admins && admins.length > 0) {
      const notificationRows = admins.map((admin) => ({
        user_id: admin.id,
        title: "New access request",
        body: `New access request from ${request.first_name} ${request.last_name} (${request.email}).`,
        category: "access_request",
        kind: "REQUEST_ACCESS_NEW",
        meta: {
          request_id: requestData.id,
          name: `${request.first_name} ${request.last_name}`,
          email: request.email,
          phone: request.phone || null,
          created_at: new Date().toISOString(),
        },
      }));

      // Insert notifications
      const { error: notifyError } = await supabase
        .from("user_notifications")
        .insert(notificationRows);

      if (notifyError) {
        console.error("Error creating notifications:", notifyError);
      } else {
        // Broadcast notifications to each admin
        for (const admin of admins) {
          const notificationPayload = {
            type: "notification",
            notification_id: notificationRows.find((n) => n.user_id === admin.id)?.user_id || "",
            recipient_user_id: admin.id,
            category: "access_request",
            kind: "REQUEST_ACCESS_NEW",
            title: "New access request",
            body: `New access request from ${request.first_name} ${request.last_name} (${request.email}).`,
            meta: {
              request_id: requestData.id,
              name: `${request.first_name} ${request.last_name}`,
              email: request.email,
              phone: request.phone || null,
              created_at: new Date().toISOString(),
            },
            created_at: new Date().toISOString(),
          };

          // Broadcast via secure-broadcast
          const broadcastBody = JSON.stringify({
            topic: `notifications:user:${admin.id}`,
            event: "notification.created",
            payload: notificationPayload,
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

          // Call secure-broadcast (fire and forget - don't wait for response)
          fetch(`${supabaseUrl}/functions/v1/secure-broadcast`, {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              "x-signature": signatureHex,
              "Authorization": `Bearer ${supabaseServiceRoleKey}`,
            },
            body: broadcastBody,
          }).catch((err) => console.error("Broadcast error:", err));
        }

        // Also broadcast to shared admin channel
        const adminChannelPayload = {
          type: "access_request",
          request_id: requestData.id,
          name: `${request.first_name} ${request.last_name}`,
          email: request.email,
          created_at: new Date().toISOString(),
        };

        const adminBroadcastBody = JSON.stringify({
          topic: "dashboard:admins",
          event: "access_request.new",
          payload: adminChannelPayload,
          privateChannel: true,
        });

        const encoder = new TextEncoder();
        const key = encoder.encode(hmacSecret);
        const data = encoder.encode(adminBroadcastBody);
        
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

        fetch(`${supabaseUrl}/functions/v1/secure-broadcast`, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-signature": signatureHex,
            "Authorization": `Bearer ${supabaseServiceRoleKey}`,
          },
          body: adminBroadcastBody,
        }).catch((err) => console.error("Admin channel broadcast error:", err));
      }
    }

    // Optionally create notification for requester
    // (This would require the requester to have an auth.users entry, which they might not yet)

    return new Response(
      JSON.stringify({ success: true, request_id: requestData.id }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in request-access-submit:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
