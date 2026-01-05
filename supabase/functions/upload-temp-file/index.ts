declare const Deno: {
  env: { get(name: string): string | undefined };
  serve(handler: (req: Request) => Response | Promise<Response>): void;
};
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function getContentType(name: string): string {
  const lower = name.toLowerCase();
  if (lower.endsWith(".pdf")) return "application/pdf";
  if (lower.endsWith(".png")) return "image/png";
  if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
  if (lower.endsWith(".gif")) return "image/gif";
  if (lower.endsWith(".webp")) return "image/webp";
  if (lower.endsWith(".txt")) return "text/plain";
  if (lower.endsWith(".csv")) return "text/csv";
  if (lower.endsWith(".xlsx")) return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  if (lower.endsWith(".docx")) return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  if (lower.endsWith(".doc")) return "application/msword";
  return "application/octet-stream";
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization") || "";
    const requesterToken = authHeader.startsWith("Bearer ")
      ? authHeader.substring("Bearer ".length)
      : "";
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return new Response(JSON.stringify({ error: "Server configuration error" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Ensure bucket exists and is public
    const bucketResp = await fetch(`${supabaseUrl}/storage/v1/bucket/chat_documents`, {
      headers: {
        "Authorization": `Bearer ${supabaseServiceRoleKey}`,
        "apikey": supabaseServiceRoleKey,
        "Accept": "application/json",
      },
    });
    if (bucketResp.status === 404) {
      const createBucketResp = await fetch(`${supabaseUrl}/storage/v1/bucket`, {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${supabaseServiceRoleKey}`,
          "apikey": supabaseServiceRoleKey,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ name: "chat_documents", public: true }),
      });
      if (!createBucketResp.ok) {
        const text = await createBucketResp.text();
        return new Response(JSON.stringify({ error: `Bucket creation failed: ${createBucketResp.status} ${text}` }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    const body = await req.json().catch(() => null);
    const name = body?.name as string | undefined;
    const b64 = body?.b64 as string | undefined;
    if (!name || !b64) {
      return new Response(JSON.stringify({ error: "Missing file name or data" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    const unique = crypto.randomUUID();
    const safeName = name.replace(/[^\w\-.]+/g, "_");
    const path = `documents/${unique}-${safeName}`;
    const contentType = getContentType(safeName);

    const uploadResp = await fetch(`${supabaseUrl}/storage/v1/object/chat_documents/${path}`, {
      method: "POST",
      headers: {
        "Content-Type": contentType,
        "Authorization": `Bearer ${supabaseServiceRoleKey}`,
        "apikey": supabaseServiceRoleKey,
        "x-client-auth": requesterToken,
      },
      body: bytes,
    });
    if (!uploadResp.ok) {
      const text = await uploadResp.text();
      return new Response(JSON.stringify({ error: `Upload failed: ${uploadResp.status} ${text}` }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const url = `${supabaseUrl}/storage/v1/object/public/chat_documents/${path}`;
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    return new Response(JSON.stringify({ url, path, expiresAt }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error: unknown) {
    return new Response(JSON.stringify({ error: "Internal server error", details: String(error) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
