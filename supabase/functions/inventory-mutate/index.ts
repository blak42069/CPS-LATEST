import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface InventoryMutateRequest {
  action: "add" | "update" | "remove" | "stock_update" | "discontinue" | "price_change";
  item_id?: string;
  payload: Record<string, any>;
  actor_user_id: string;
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
    const request: InventoryMutateRequest = await req.json();

    // Validate request
    if (!request.action || !request.payload || !request.actor_user_id) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: action, payload, actor_user_id" }),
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

    let itemData: any = null;
    let oldValues: Record<string, any> = {};

    // Perform inventory mutation
    if (request.action === "add") {
      const { data: newItem, error: insertError } = await supabase
        .from("items")
        .insert(request.payload)
        .select()
        .single();

      if (insertError) {
        return new Response(
          JSON.stringify({ error: "Failed to add item", details: insertError.message }),
          {
            status: 500,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }

      itemData = newItem;
    } else if (request.item_id) {
      // Get existing item for old values
      const { data: existingItem } = await supabase
        .from("items")
        .select("*")
        .eq("id", request.item_id)
        .single();

      if (!existingItem) {
        return new Response(
          JSON.stringify({ error: "Item not found" }),
          {
            status: 404,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }

      oldValues = existingItem;

      if (request.action === "update") {
        const { data: updatedItem, error: updateError } = await supabase
          .from("items")
          .update(request.payload)
          .eq("id", request.item_id)
          .select()
          .single();

        if (updateError) {
          return new Response(
            JSON.stringify({ error: "Failed to update item", details: updateError.message }),
            {
              status: 500,
              headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
          );
        }

        itemData = updatedItem;
      } else if (request.action === "remove") {
        await supabase
          .from("items")
          .delete()
          .eq("id", request.item_id);

        itemData = existingItem;
      } else if (request.action === "discontinue") {
        const { data: updatedItem, error: updateError } = await supabase
          .from("items")
          .update({ is_discontinued: true, ...request.payload })
          .eq("id", request.item_id)
          .select()
          .single();

        if (updateError) {
          return new Response(
            JSON.stringify({ error: "Failed to discontinue item", details: updateError.message }),
            {
              status: 500,
              headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
          );
        }

        itemData = updatedItem;
      } else if (request.action === "stock_update") {
        const { data: updatedItem, error: updateError } = await supabase
          .from("items")
          .update(request.payload)
          .eq("id", request.item_id)
          .select()
          .single();

        if (updateError) {
          return new Response(
            JSON.stringify({ error: "Failed to update stock", details: updateError.message }),
            {
              status: 500,
              headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
          );
        }

        itemData = updatedItem;
      } else if (request.action === "price_change") {
        // Check if item is in stock with us (filtering rule)
        if (!existingItem.in_stock_with_us) {
          return new Response(
            JSON.stringify({ error: "Price change notifications only apply to items in stock with us" }),
            {
              status: 400,
              headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
          );
        }

        // Record price history
        await supabase.from("item_price_history").insert({
          item_id: request.item_id,
          old_price: existingItem.unit_price,
          new_price: request.payload.unit_price,
          changed_by: request.actor_user_id,
        });

        const { data: updatedItem, error: updateError } = await supabase
          .from("items")
          .update(request.payload)
          .eq("id", request.item_id)
          .select()
          .single();

        if (updateError) {
          return new Response(
            JSON.stringify({ error: "Failed to update price", details: updateError.message }),
            {
              status: 500,
              headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
          );
        }

        itemData = updatedItem;
      }
    }

    if (!itemData) {
      return new Response(
        JSON.stringify({ error: "Item data not available" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Determine notification kind
    const kindMap: Record<string, string> = {
      add: "INVENTORY_ITEM_ADDED",
      update: "INVENTORY_ITEM_UPDATED",
      remove: "INVENTORY_ITEM_REMOVED",
      stock_update: "INVENTORY_STOCK_UPDATED",
      discontinue: "INVENTORY_ITEM_DISCONTINUED",
      price_change: "INVENTORY_PRICE_CHANGED",
    };

    const kind = kindMap[request.action] || "INVENTORY_ITEM_UPDATED";

    // Check for low stock (only if in stock with us)
    let lowStockKind: string | null = null;
    if (itemData.in_stock_with_us && itemData.stock_quantity !== null && itemData.stock_quantity < 10) {
      lowStockKind = "INVENTORY_LOW_STOCK";
    }

    // Get all admin users
    const { data: admins } = await supabase
      .from("users")
      .select("id")
      .eq("is_admin", true)
      .eq("is_active", true);

    // Filter out the actor from admin notifications
    // The actor will receive their own "You" notification, not the admin notification
    const otherAdmins = admins?.filter((admin) => admin.id !== request.actor_user_id) || [];

    // Build notification meta
    const itemName = itemData.description || itemData.supplier_code || "Unknown Item";
    const meta = {
      item_id: itemData.id,
      sku: itemData.supplier_code,
      item_name: itemName,
      old_values: oldValues,
      new_values: itemData,
      ...actorInfo,
    };

    // Create admin notifications (only for other admins, not the actor)
    if (otherAdmins.length > 0) {
      const titleMap: Record<string, string> = {
        add: `New product added: ${itemName}`,
        update: `Product updated: ${itemName}`,
        remove: `Product removed: ${itemName}`,
        stock_update: `Stock updated for ${itemName}`,
        discontinue: `${itemName} marked as discontinued`,
        price_change: `Price changed for ${itemName}`,
      };

      const bodyMap: Record<string, string> = {
        add: `New product ${itemName} has been added to inventory.`,
        update: `Product ${itemName} has been updated.`,
        remove: `Product ${itemName} has been removed from inventory.`,
        stock_update: `Stock for ${itemName} updated from ${oldValues.stock_quantity || 0} to ${itemData.stock_quantity || 0}.`,
        discontinue: `${itemName} has been marked as discontinued.`,
        price_change: `Price for ${itemName} changed from R${oldValues.unit_price || 0} to R${itemData.unit_price || 0}.`,
      };

      const adminNotifications = otherAdmins.map((admin) => ({
        user_id: admin.id,
        title: titleMap[request.action] || `Inventory update: ${itemName}`,
        body: bodyMap[request.action] || `Inventory item ${itemName} has been updated.`,
        category: "inventory",
        kind,
        meta,
      }));

      // Add low stock notification if applicable
      if (lowStockKind) {
        const lowStockNotifications = otherAdmins.map((admin) => ({
          user_id: admin.id,
          title: `Low stock alert: ${itemName}`,
          body: `${itemName} is running low (${itemData.stock_quantity} remaining).`,
          category: "inventory",
          kind: lowStockKind!,
          meta: { ...meta, is_low_stock: true },
        }));

        adminNotifications.push(...lowStockNotifications);
      }

      await supabase.from("user_notifications").insert(adminNotifications);

      // Broadcast to other admins
      for (const notification of adminNotifications) {
        const payload = {
          type: "notification",
          notification_id: notification.user_id,
          recipient_user_id: notification.user_id,
          category: "inventory",
          kind: notification.kind,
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
    const actorTitleMap: Record<string, string> = {
      add: `Product added: ${itemName}`,
      update: `Product updated: ${itemName}`,
      remove: `Product removed: ${itemName}`,
      stock_update: `You updated stock for ${itemName}`,
      discontinue: `You marked ${itemName} as discontinued`,
      price_change: `You changed price for ${itemName}`,
    };

    const actorBodyMap: Record<string, string> = {
      add: `You added new product ${itemName} to inventory.`,
      update: `You updated product ${itemName}.`,
      remove: `You removed product ${itemName} from inventory.`,
      stock_update: `You updated stock for ${itemName} from ${oldValues.stock_quantity || 0} to ${itemData.stock_quantity || 0}.`,
      discontinue: `You marked ${itemName} as discontinued.`,
      price_change: `You changed price for ${itemName} from R${oldValues.unit_price || 0} to R${itemData.unit_price || 0}.`,
    };

    const actorNotification = {
      user_id: request.actor_user_id,
      title: actorTitleMap[request.action] || `Inventory update: ${itemName}`,
      body: actorBodyMap[request.action] || `You updated inventory item ${itemName}.`,
      category: "inventory",
      kind,
      meta: {
        item_id: itemData.id,
        sku: itemData.supplier_code,
        item_name: itemName,
      },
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
        category: "inventory",
        kind,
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
      JSON.stringify({ success: true, item: itemData }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in inventory-mutate:", error);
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
