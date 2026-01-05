import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface NotificationRequest {
  user_id?: string;
  user_ids?: string[];
  title: string;
  message: string;
  type: string;
  send_email?: boolean;
  channels?: ("in_app" | "email")[];
  related_id?: string;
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

    const request: NotificationRequest = await req.json();

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log("Dispatching notifications...");

    const channels = request.channels || ["in_app"];
    const userIds = request.user_ids || (request.user_id ? [request.user_id] : []);

    if (userIds.length === 0) {
      throw new Error("No user IDs provided");
    }

    const results: any[] = [];
    const supabaseFunctionsUrl = `${supabaseUrl}/functions/v1`;

    // Process each user
    for (const userId of userIds) {
      const userResult: any = { user_id: userId, channels: {} };

      // Send in-app notification
      if (channels.includes("in_app")) {
        try {
          const { data: notification, error: notifError } = await supabase
            .from("notifications")
            .insert({
              user_id: userId,
              title: request.title,
              message: request.message,
              type: request.type,
              related_id: request.related_id,
              is_read: false,
              created_at: new Date().toISOString(),
              updated_at: new Date().toISOString(),
            })
            .select()
            .single();

          if (notifError) throw notifError;

          userResult.channels.in_app = { success: true, notification_id: notification.id };
        } catch (error) {
          userResult.channels.in_app = { success: false, error: error.message };
        }
      }

      // Send email notification
      if (channels.includes("email") || request.send_email) {
        try {
          // Get user email
          const { data: user, error: userError } = await supabase
            .from("users")
            .select("email, first_name, last_name")
            .eq("id", userId)
            .single();

          if (userError) throw userError;

          if (user.email) {
            const emailResponse = await fetch(
              `${supabaseFunctionsUrl}/send-email`,
              {
                method: "POST",
                headers: {
                  "Content-Type": "application/json",
                  Authorization: `Bearer ${supabaseServiceKey}`,
                },
                body: JSON.stringify({
                  to: user.email,
                  subject: request.title,
                  html: `
                    <h2>${request.title}</h2>
                    <p>${request.message}</p>
                    <p>Best regards,<br>CPS Smart Central</p>
                  `,
                  type: request.type,
                }),
              }
            );

            if (emailResponse.ok) {
              userResult.channels.email = { success: true };
            } else {
              throw new Error(`Email failed: ${emailResponse.statusText}`);
            }
          } else {
            userResult.channels.email = {
              success: false,
              error: "User has no email address",
            };
          }
        } catch (error) {
          userResult.channels.email = { success: false, error: error.message };
        }
      }

      results.push(userResult);
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: `Dispatched notifications to ${userIds.length} user(s)`,
        results,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error dispatching notifications:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to dispatch notifications",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

