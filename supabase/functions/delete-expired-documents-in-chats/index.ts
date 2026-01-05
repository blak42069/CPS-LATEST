declare const Deno: {
  env: { get(name: string): string | undefined };
  serve(handler: (req: Request) => Response | Promise<Response>): void;
};
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req: Request) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Verify authorization (should be called by cron service)
    // Accepts either CRON_SECRET or service role key (from call_edge_function_via_cron)
    const authHeader = req.headers.get("Authorization");
    const cronSecret = Deno.env.get("CRON_SECRET");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    
    // If CRON_SECRET is set, require it; otherwise allow service role key
    if (cronSecret) {
      if (authHeader !== `Bearer ${cronSecret}`) {
        return new Response(
          JSON.stringify({ error: "Unauthorized" }),
          {
            status: 401,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
    } else if (serviceRoleKey && authHeader !== `Bearer ${serviceRoleKey}`) {
      // If no CRON_SECRET, require service role key
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    console.log("Starting cleanup of expired documents in chats...");

    const nowIso = new Date().toISOString();
    const messagesResp = await fetch(`${supabaseUrl}/rest/v1/messages?select=id,content`, {
      headers: {
        "Authorization": `Bearer ${supabaseServiceRoleKey}`,
        "apikey": supabaseServiceRoleKey,
        "Accept": "application/json",
      },
    });
    if (!messagesResp.ok) {
      const text = await messagesResp.text();
      return new Response(
        JSON.stringify({ error: "Failed to query expired documents", details: text }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }
    const candidateMessages = await messagesResp.json();

    const expired = [];
    if (candidateMessages && candidateMessages.length > 0) {
      for (const msg of candidateMessages as Array<{ id: string; content: string }>) {
        try {
          const c = (msg.content || "").trim();
          if (c.startsWith("{") && c.endsWith("}")) {
            const obj = JSON.parse(c);
            if (obj && obj.type === "attachment") {
              const expiresAt = obj.expiresAt as string | undefined;
              const url = obj.url as string | undefined;
              if (expiresAt && url) {
                const expiresDate = new Date(expiresAt);
                if (!isNaN(expiresDate.getTime()) && expiresDate.toISOString() < nowIso) {
                  expired.push({ id: msg.id, url });
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    if (expired.length === 0) {
      console.log("No expired chat documents found");
      return new Response(
        JSON.stringify({ 
          success: true, 
          message: "No expired documents found in chats",
          deleted_count: 0 
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    console.log(`Found ${expired.length} expired chat document(s)`);

    // Extract storage paths from URLs
    const storagePaths: string[] = [];
    const invalidUrls: string[] = [];
    for (const message of expired) {
      if (message.url) {
        try {
          // Extract path from URL (format: https://project.supabase.co/storage/v1/object/public/chat_documents/documents/filename)
          const urlParts = message.url.split("/chat_documents/");
          if (urlParts.length > 1) {
            const path = urlParts[1];
            storagePaths.push(path);
          } else {
            // URL doesn't match expected format
            invalidUrls.push(message.url);
            console.warn(`Invalid document URL format: ${message.url}`);
          }
        } catch (error) {
          console.error(`Error parsing URL for message ${message.id}: ${error}`);
          invalidUrls.push(message.url || 'unknown');
        }
      }
    }
    
    if (invalidUrls.length > 0) {
      console.warn(`Found ${invalidUrls.length} message(s) with invalid document URLs`);
    }

    // Delete files from storage
    let deletedCount = 0;
    if (storagePaths.length > 0) {
      const deleteResp = await fetch(`${supabaseUrl}/storage/v1/object/chat_documents/remove`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${supabaseServiceRoleKey}`,
          "apikey": supabaseServiceRoleKey,
        },
        body: JSON.stringify({ paths: storagePaths }),
      });
      if (!deleteResp.ok) {
        const text = await deleteResp.text();
        console.error("Error deleting files from storage:", text);
      } else {
        deletedCount = storagePaths.length;
        console.log(`Deleted ${deletedCount} expired chat documents from storage`);
      }
    }

    // Note: We don't delete the messages themselves, just the files
    // The messages remain in the database but with expired document URLs
    // This allows users to see that a document was sent but is no longer available

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: `Deleted ${deletedCount} expired chat documents`,
        deleted_count: deletedCount,
        expired_messages_count: expired.length
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error: unknown) {
    console.error("Error in delete-expired-documents-in-chats:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(error) }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
