import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface UpdatePermissionsRequest {
  target_user_id: string;
  new_permissions?: string[];
  new_roles?: string[];
  action: string; // "access_revoked" | "permissions_added" | "permissions_updated" | "permissions_removed" | "roles_added" | "roles_changed" | "roles_removed"
  admin_user_id: string;
  old_permissions?: string[];
  old_roles?: string[];
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Get auth token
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

    // Initialize Supabase client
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
    const request: UpdatePermissionsRequest = await req.json();

    // Validate request
    if (!request.target_user_id || !request.action || !request.admin_user_id) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: target_user_id, action, admin_user_id" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get admin profile
    const { data: adminProfile, error: adminError } = await supabase
      .from("users")
      .select("id, first_name, last_name, email, phone, is_admin")
      .eq("id", request.admin_user_id)
      .single();

    if (adminError || !adminProfile || !adminProfile.is_admin) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Admin access required" }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get target user profile
    const { data: targetUser, error: targetError } = await supabase
      .from("users")
      .select("id, first_name, last_name, email")
      .eq("id", request.target_user_id)
      .single();

    if (targetError || !targetUser) {
      return new Response(
        JSON.stringify({ error: "Target user not found" }),
        {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Build admin info object
    const adminInfo = {
      admin_user_id: adminProfile.id,
      admin_first_name: adminProfile.first_name,
      admin_last_name: adminProfile.last_name,
      admin_email: adminProfile.email,
      admin_phone: adminProfile.phone || null,
      admin_role: adminProfile.is_admin ? "Super Admin" : "Admin",
    };

    // Apply permission/role changes in transaction
    // This is a simplified version - you may need to adjust based on your actual schema
    if (request.new_permissions) {
      // Delete old permissions
      await supabase
        .from("user_permissions")
        .delete()
        .eq("user_id", request.target_user_id);

      // Insert new permissions
      if (request.new_permissions.length > 0) {
        const permissionRows = request.new_permissions.map((perm) => ({
          user_id: request.target_user_id,
          permission: perm,
          granted_by_user_id: request.admin_user_id,
        }));

        await supabase.from("user_permissions").insert(permissionRows);
      }
    }

    if (request.new_roles) {
      // Update user roles (assuming single role per user)
      await supabase
        .from("user_roles")
        .delete()
        .eq("user_id", request.target_user_id);

      if (request.new_roles.length > 0) {
        const roleRows = request.new_roles.map((role) => ({
          user_id: request.target_user_id,
          role_name: role,
          assigned_by_user_id: request.admin_user_id,
        }));

        await supabase.from("user_roles").insert(roleRows);
      }
    }

    // Get all admin users for notifications
    const { data: allAdmins } = await supabase
      .from("users")
      .select("id")
      .eq("is_admin", true)
      .eq("is_active", true);

    // Filter out the admin who performed the action from admin notifications
    // They will receive a separate "You" notification if needed
    const otherAdmins = allAdmins?.filter((admin) => admin.id !== request.admin_user_id) || [];

    // Determine notification kind based on action
    const kindMap: Record<string, string> = {
      access_revoked: "USER_ACCESS_REVOKED",
      permissions_added: "USER_PERMISSIONS_ADDED",
      permissions_updated: "USER_PERMISSIONS_UPDATED",
      permissions_removed: "USER_PERMISSIONS_REMOVED",
      roles_added: "USER_ROLE_ADDED",
      roles_changed: "USER_ROLE_CHANGED",
      roles_removed: "USER_ROLE_REMOVED",
    };

    const kind = kindMap[request.action] || "USER_PERMISSIONS_UPDATED";

    // Create notifications for other admins (excluding the admin who performed the action)
    if (otherAdmins.length > 0) {
      const adminNotifications = otherAdmins.map((admin) => ({
        user_id: admin.id,
        title: `Permissions updated for ${targetUser.first_name} ${targetUser.last_name}`,
        body: `${adminInfo.admin_first_name} ${adminInfo.admin_last_name} (${adminInfo.admin_role}) updated permissions for ${targetUser.first_name} ${targetUser.last_name}.`,
        category: "permissions",
        kind,
        meta: {
          target_user_id: request.target_user_id,
          target_user_name: `${targetUser.first_name} ${targetUser.last_name}`,
          old_permissions: request.old_permissions || [],
          new_permissions: request.new_permissions || [],
          old_roles: request.old_roles || [],
          new_roles: request.new_roles || [],
          ...adminInfo,
        },
      }));

      await supabase.from("user_notifications").insert(adminNotifications);

      // Broadcast to each other admin
      for (const admin of otherAdmins) {
        const notification = adminNotifications.find((n) => n.user_id === admin.id);
        if (notification) {
          const payload = {
            type: "notification",
            notification_id: notification.user_id, // This will be replaced with actual notification ID
            recipient_user_id: admin.id,
            category: "permissions",
            kind,
            title: notification.title,
            body: notification.body,
            meta: notification.meta,
            created_at: new Date().toISOString(),
          };

          await broadcastNotification(
            supabaseUrl,
            supabaseServiceRoleKey,
            hmacSecret,
            `notifications:user:${admin.id}`,
            payload
          );
        }
      }
    }

    // Create notification for the admin who performed the action
    const adminActorNotification = {
      user_id: request.admin_user_id,
      title: `You updated permissions for ${targetUser.first_name} ${targetUser.last_name}`,
      body: `You ${request.action.replace("_", " ")} permissions for ${targetUser.first_name} ${targetUser.last_name}.`,
      category: "permissions",
      kind,
      meta: {
        target_user_id: request.target_user_id,
        target_user_name: `${targetUser.first_name} ${targetUser.last_name}`,
        old_permissions: request.old_permissions || [],
        new_permissions: request.new_permissions || [],
        old_roles: request.old_roles || [],
        new_roles: request.new_roles || [],
        ...adminInfo,
      },
    };

    const { data: insertedAdminActorNotification } = await supabase
      .from("user_notifications")
      .insert(adminActorNotification)
      .select()
      .single();

    if (insertedAdminActorNotification) {
      const payload = {
        type: "notification",
        notification_id: insertedAdminActorNotification.id,
        recipient_user_id: request.admin_user_id,
        category: "permissions",
        kind,
        title: adminActorNotification.title,
        body: adminActorNotification.body,
        meta: adminActorNotification.meta,
        created_at: new Date().toISOString(),
      };

      await broadcastNotification(
        supabaseUrl,
        supabaseServiceRoleKey,
        hmacSecret,
        `notifications:user:${request.admin_user_id}`,
        payload
      );
    }

    // Create notification for affected user
    const userNotification = {
      user_id: request.target_user_id,
      title: "Your permissions have been updated",
      body: `Your permissions have been ${request.action.replace("_", " ")}.`,
      category: "permissions",
      kind,
      meta: {
        admin_user_id: request.admin_user_id,
        admin_name: `${adminInfo.admin_first_name} ${adminInfo.admin_last_name}`,
        old_permissions: request.old_permissions || [],
        new_permissions: request.new_permissions || [],
        old_roles: request.old_roles || [],
        new_roles: request.new_roles || [],
      },
    };

    const { data: insertedNotification } = await supabase
      .from("user_notifications")
      .insert(userNotification)
      .select()
      .single();

    if (insertedNotification) {
      const payload = {
        type: "notification",
        notification_id: insertedNotification.id,
        recipient_user_id: request.target_user_id,
        category: "permissions",
        kind,
        title: userNotification.title,
        body: userNotification.body,
        meta: userNotification.meta,
        created_at: new Date().toISOString(),
      };

      await broadcastNotification(
        supabaseUrl,
        supabaseServiceRoleKey,
        hmacSecret,
        `notifications:user:${request.target_user_id}`,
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
    console.error("Error in update-user-permissions:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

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
