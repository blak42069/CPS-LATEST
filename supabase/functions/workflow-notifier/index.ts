import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface WorkflowNotificationRequest {
  actor_user_id: string;
  target_client_id?: string;
  quote_id?: string;
  invoice_id?: string;
  action: string; // CLIENT_CREATED, CLIENT_UPDATED, CLIENT_DELETED, QUOTE_CREATED, etc.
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
    const request: WorkflowNotificationRequest = await req.json();

    // Validate request
    if (!request.actor_user_id || !request.action) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: actor_user_id, action" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get actor profile
    const { data: actorProfile, error: actorError } = await supabase
      .from("users")
      .select("id, first_name, last_name, email, phone, is_admin")
      .eq("id", request.actor_user_id)
      .single();

    if (actorError || !actorProfile) {
      return new Response(
        JSON.stringify({ error: "Actor user not found" }),
        {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const actorInfo = {
      actor_user_id: actorProfile.id,
      actor_first_name: actorProfile.first_name,
      actor_last_name: actorProfile.last_name,
      actor_email: actorProfile.email,
      actor_phone: actorProfile.phone || null,
      actor_role: actorProfile.is_admin ? "Super Admin" : "User",
    };

    // Fetch related entities
    let clientData: any = null;
    let quoteData: any = null;
    let invoiceData: any = null;

    if (request.target_client_id) {
      const { data: client } = await supabase
        .from("clients")
        .select("id, name")
        .eq("id", request.target_client_id)
        .single();
      clientData = client;
    }

    if (request.quote_id) {
      const { data: quote } = await supabase
        .from("quotes")
        .select("id, doc_number, client_name, created_at, date, total, items, document_type, client_contact_first_name, client_contact_last_name, client_contact_phone, client_contact_email")
        .eq("id", request.quote_id)
        .single();
      quoteData = quote;
    }

    if (request.invoice_id) {
      const { data: invoice } = await supabase
        .from("quotes")
        .select("id, doc_number, client_name, created_at")
        .eq("id", request.invoice_id)
        .eq("document_type", "invoice")
        .single();
      invoiceData = invoice;
    }

    // Build notification content based on action
    const notificationContent = buildNotificationContent(
      request.action,
      actorInfo,
      clientData,
      quoteData,
      invoiceData,
      request.extra || {}
    );

    // Get all admin users
    const { data: admins } = await supabase
      .from("users")
      .select("id")
      .eq("is_admin", true)
      .eq("is_active", true);

    // Filter out the actor from admin notifications
    // The actor will receive their own "You" notification, not the admin notification
    const otherAdmins = admins?.filter((admin) => admin.id !== request.actor_user_id) || [];

    // Create admin notifications (only for other admins, not the actor)
    if (otherAdmins.length > 0) {
      const adminNotifications = otherAdmins.map((admin) => ({
        user_id: admin.id,
        title: notificationContent.adminTitle,
        body: notificationContent.adminBody,
        category: "workflow",
        kind: request.action,
        meta: {
          ...notificationContent.meta,
          ...actorInfo,
        },
      }));

      await supabase.from("user_notifications").insert(adminNotifications);

      // Broadcast to other admins
      for (const notification of adminNotifications) {
        const payload = {
          type: "notification",
          notification_id: notification.user_id,
          recipient_user_id: notification.user_id,
          category: "workflow",
          kind: request.action,
          title: notification.title,
          body: notification.body,
          meta: notification.meta,
          created_at: new Date().toISOString(),
        };

        await broadcastNotification(
          supabaseUrl,
          supabaseServiceRoleKey,
          hmacSecret,
          `notifications:user:${notification.user_id}`,
          payload
        );
      }
    }

    // Create actor notification
    const actorNotification = {
      user_id: request.actor_user_id,
      title: notificationContent.actorTitle,
      body: notificationContent.actorBody,
      category: "workflow",
      kind: request.action,
      meta: notificationContent.meta,
    };

    const { data: insertedActorNotification } = await supabase
      .from("user_notifications")
      .insert(actorNotification)
      .select()
      .single();

    if (insertedActorNotification) {
      const payload = {
        type: "notification",
        notification_id: insertedActorNotification.id,
        recipient_user_id: request.actor_user_id,
        category: "workflow",
        kind: request.action,
        title: actorNotification.title,
        body: actorNotification.body,
        meta: actorNotification.meta,
        created_at: new Date().toISOString(),
      };

      await broadcastNotification(
        supabaseUrl,
        supabaseServiceRoleKey,
        hmacSecret,
        `notifications:user:${request.actor_user_id}`,
        payload
      );
    }

    return new Response(
      JSON.stringify({ success: true }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in workflow-notifier:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

function buildNotificationContent(
  action: string,
  actorInfo: any,
  clientData: any,
  quoteData: any,
  invoiceData: any,
  extra: Record<string, any>
) {
  const actorName = `${actorInfo.actor_first_name} ${actorInfo.actor_last_name}`;
  
  switch (action) {
    case "CLIENT_CREATED":
      return {
        actorTitle: "Client created",
        actorBody: `You added new client ${clientData?.name || "Unknown"}.`,
        adminTitle: "New client added",
        adminBody: `${actorName} added client ${clientData?.name || "Unknown"}.`,
        meta: {
          client_id: clientData?.id,
          client_name: clientData?.name,
          timestamp: new Date().toISOString(),
        },
      };

    case "CLIENT_UPDATED":
      return {
        actorTitle: "Client updated",
        actorBody: `You updated client ${clientData?.name || "Unknown"}.`,
        adminTitle: "Client updated",
        adminBody: `${actorName} updated client ${clientData?.name || "Unknown"}.`,
        meta: {
          client_id: clientData?.id,
          client_name: clientData?.name,
          fields_changed: extra.fields_changed || [],
          timestamp: new Date().toISOString(),
        },
      };

    case "CLIENT_DELETED":
      return {
        actorTitle: "Client removed",
        actorBody: `You removed client ${clientData?.name || "Unknown"}.`,
        adminTitle: "Client removed",
        adminBody: `${actorName} removed client ${clientData?.name || "Unknown"}.`,
        meta: {
          client_id: clientData?.id,
          client_name: clientData?.name,
          is_soft_delete: extra.is_soft_delete || false,
          timestamp: new Date().toISOString(),
        },
      };

    case "QUOTE_CREATED":
      // Calculate item count
      const items = quoteData?.items as any[] || [];
      const itemCount = items.length;
      
      // Format client contact info
      let clientContact: string | null = null;
      const contactFirstName = quoteData?.client_contact_first_name || "";
      const contactLastName = quoteData?.client_contact_last_name || "";
      const contactPhone = quoteData?.client_contact_phone || "";
      const contactEmail = quoteData?.client_contact_email || "";
      
      if (contactFirstName || contactLastName) {
        const name = `${contactFirstName} ${contactLastName}`.trim();
        if (contactPhone) {
          clientContact = `${name} • ${contactPhone}`;
        } else if (contactEmail) {
          clientContact = `${name} • ${contactEmail}`;
        } else {
          clientContact = name;
        }
      } else if (contactPhone) {
        clientContact = contactPhone;
      } else if (contactEmail) {
        clientContact = contactEmail;
      }
      
      return {
        actorTitle: "Quote created",
        actorBody: `You created quote ${quoteData?.doc_number || "Unknown"} for ${quoteData?.client_name || "Unknown"}.`,
        adminTitle: "New quote created",
        adminBody: `${actorName} created quote ${quoteData?.doc_number || "Unknown"} for ${quoteData?.client_name || "Unknown"}.`,
        meta: {
          quote_id: quoteData?.id,
          quote_number: quoteData?.doc_number,
          client_id: extra.client_id,
          client_name: quoteData?.client_name,
          quote_total: quoteData?.total || null,
          item_count: itemCount,
          document_type: quoteData?.document_type || "Quote",
          quote_date: quoteData?.date ? new Date(quoteData.date).toISOString() : null,
          client_contact: clientContact,
          timestamp: new Date().toISOString(),
        },
      };

    case "QUOTE_VERSION_CHANGED":
      return {
        actorTitle: "Quote version changed",
        actorBody: `You created version ${extra.new_version || "?"} of quote ${quoteData?.doc_number || "Unknown"}.`,
        adminTitle: "Quote version changed",
        adminBody: `${actorName} created version ${extra.new_version || "?"} of quote ${quoteData?.doc_number || "Unknown"}.`,
        meta: {
          quote_id: quoteData?.id,
          quote_number: quoteData?.doc_number,
          old_version: extra.old_version,
          new_version: extra.new_version,
          client_name: quoteData?.client_name,
          timestamp: new Date().toISOString(),
        },
      };

    case "INVOICE_GENERATED":
      return {
        actorTitle: "Invoice generated",
        actorBody: `You generated invoice ${invoiceData?.doc_number || "Unknown"} from quote ${extra.quote_number || "Unknown"}.`,
        adminTitle: "Invoice generated",
        adminBody: `${actorName} generated invoice ${invoiceData?.doc_number || "Unknown"} from quote ${extra.quote_number || "Unknown"}.`,
        meta: {
          invoice_id: invoiceData?.id,
          invoice_number: invoiceData?.doc_number,
          quote_id: extra.quote_id,
          quote_number: extra.quote_number,
          client_name: invoiceData?.client_name,
          timestamp: new Date().toISOString(),
        },
      };

    case "QUOTE_DOWNLOADED":
      return {
        actorTitle: "Quote downloaded",
        actorBody: `You downloaded quote ${quoteData?.doc_number || "Unknown"}.`,
        adminTitle: "Quote downloaded",
        adminBody: `${actorName} downloaded quote ${quoteData?.doc_number || "Unknown"}.`,
        meta: {
          quote_id: quoteData?.id,
          quote_number: quoteData?.doc_number,
          client_name: quoteData?.client_name,
          timestamp: new Date().toISOString(),
        },
      };

    case "INVOICE_DOWNLOADED":
      return {
        actorTitle: "Invoice downloaded",
        actorBody: `You downloaded invoice ${invoiceData?.doc_number || "Unknown"}.`,
        adminTitle: "Invoice downloaded",
        adminBody: `${actorName} downloaded invoice ${invoiceData?.doc_number || "Unknown"}.`,
        meta: {
          invoice_id: invoiceData?.id,
          invoice_number: invoiceData?.doc_number,
          client_name: invoiceData?.client_name,
          timestamp: new Date().toISOString(),
        },
      };

    default:
      return {
        actorTitle: "Workflow event",
        actorBody: `You performed action: ${action}.`,
        adminTitle: "Workflow event",
        adminBody: `${actorName} performed action: ${action}.`,
        meta: {
          action,
          timestamp: new Date().toISOString(),
          ...extra,
        },
      };
  }
}

async function broadcastNotification(
  supabaseUrl: string,
  supabaseServiceRoleKey: string,
  hmacSecret: string,
  topic: string,
  payload: any
) {
  const broadcastBody = JSON.stringify({
    topic,
    event: "notification.created",
    payload,
    privateChannel: true,
  });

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

  await fetch(`${supabaseUrl}/functions/v1/secure-broadcast`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-signature": signatureHex,
      "Authorization": `Bearer ${supabaseServiceRoleKey}`,
    },
    body: broadcastBody,
  }).catch((err) => console.error("Broadcast error:", err));
}
