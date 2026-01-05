import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface BulkOperationRequest {
  operation_type: "import_clients" | "import_items" | "export_data" | "bulk_update_quotes";
  data?: any[];
  filters?: Record<string, any>;
  options?: Record<string, any>;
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

    const request: BulkOperationRequest = await req.json();

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log(`Processing bulk operation: ${request.operation_type}`);

    let result: any;

    switch (request.operation_type) {
      case "import_clients":
        result = await processBulkClientImport(supabase, request.data || []);
        break;

      case "import_items":
        result = await processBulkItemImport(supabase, request.data || []);
        break;

      case "export_data":
        result = await processBulkExport(supabase, request.filters || {});
        break;

      case "bulk_update_quotes":
        result = await processBulkQuoteUpdate(
          supabase,
          request.data || [],
          request.options || {}
        );
        break;

      default:
        throw new Error(`Unknown operation type: ${request.operation_type}`);
    }

    // Send completion notification if email provided
    if (request.options?.notification_email) {
      const supabaseFunctionsUrl = `${supabaseUrl}/functions/v1`;
      await fetch(`${supabaseFunctionsUrl}/send-email`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${supabaseServiceKey}`,
        },
        body: JSON.stringify({
          to: request.options.notification_email,
          subject: `Bulk Operation Completed: ${request.operation_type}`,
          html: `
            <h2>Bulk Operation Completed</h2>
            <p><strong>Operation:</strong> ${request.operation_type}</p>
            <p><strong>Status:</strong> Success</p>
            <p><strong>Records Processed:</strong> ${result.processed || 0}</p>
            <p><strong>Errors:</strong> ${result.errors || 0}</p>
          `,
          type: "general",
        }),
      });
    }

    return new Response(
      JSON.stringify({
        success: true,
        operation_type: request.operation_type,
        result,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error processing bulk operation:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to process bulk operation",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

async function processBulkClientImport(
  supabase: any,
  clients: any[]
): Promise<any> {
  let processed = 0;
  let errors = 0;
  const errorDetails: any[] = [];

  for (const client of clients) {
    try {
      // Validate required fields
      if (!client.name || !client.address) {
        errors++;
        errorDetails.push({
          client,
          error: "Missing required fields: name or address",
        });
        continue;
      }

      // Check if client already exists (by name or email)
      const { data: existing } = await supabase
        .from("clients")
        .select("id")
        .or(`name.eq.${client.name},email.eq.${client.email || ""}`)
        .limit(1)
        .single();

      if (existing) {
        // Update existing client
        const { error: updateError } = await supabase
          .from("clients")
          .update({
            ...client,
            updated_at: new Date().toISOString(),
          })
          .eq("id", existing.id);

        if (updateError) throw updateError;
      } else {
        // Insert new client
        const { error: insertError } = await supabase
          .from("clients")
          .insert({
            ...client,
            created_at: new Date().toISOString(),
            updated_at: new Date().toISOString(),
          });

        if (insertError) throw insertError;
      }

      processed++;
    } catch (error) {
      errors++;
      errorDetails.push({ client, error: error.message });
    }
  }

  return { processed, errors, error_details: errorDetails };
}

async function processBulkItemImport(
  supabase: any,
  items: any[]
): Promise<any> {
  let processed = 0;
  let errors = 0;
  const errorDetails: any[] = [];

  for (const item of items) {
    try {
      // Validate required fields
      if (
        !item.supplier_code ||
        !item.supplier_name ||
        !item.description ||
        !item.unit_price
      ) {
        errors++;
        errorDetails.push({
          item,
          error: "Missing required fields",
        });
        continue;
      }

      // Check if item already exists
      const { data: existing } = await supabase
        .from("items")
        .select("id")
        .eq("supplier_code", item.supplier_code)
        .limit(1)
        .single();

      if (existing) {
        // Update existing item
        const { error: updateError } = await supabase
          .from("items")
          .update({
            ...item,
            updated_at: new Date().toISOString(),
          })
          .eq("id", existing.id);

        if (updateError) throw updateError;
      } else {
        // Insert new item
        const { error: insertError } = await supabase.from("items").insert({
          ...item,
          created_at: new Date().toISOString(),
          updated_at: new Date().toISOString(),
        });

        if (insertError) throw insertError;
      }

      processed++;
    } catch (error) {
      errors++;
      errorDetails.push({ item, error: error.message });
    }
  }

  return { processed, errors, error_details: errorDetails };
}

async function processBulkExport(
  supabase: any,
  filters: Record<string, any>
): Promise<any> {
  const exportData: Record<string, any> = {};

  // Export clients
  if (filters.include_clients !== false) {
    const { data: clients } = await supabase.from("clients").select("*");
    exportData.clients = clients || [];
  }

  // Export items
  if (filters.include_items !== false) {
    const { data: items } = await supabase.from("items").select("*");
    exportData.items = items || [];
  }

  // Export quotes
  if (filters.include_quotes !== false) {
    const { data: quotes } = await supabase.from("quotes").select("*");
    exportData.quotes = quotes || [];
  }

  return {
    exported: Object.keys(exportData).length,
    data: exportData,
  };
}

async function processBulkQuoteUpdate(
  supabase: any,
  updates: any[],
  options: Record<string, any>
): Promise<any> {
  let processed = 0;
  let errors = 0;
  const errorDetails: any[] = [];

  for (const update of updates) {
    try {
      if (!update.id) {
        errors++;
        errorDetails.push({ update, error: "Missing quote ID" });
        continue;
      }

      const { error: updateError } = await supabase
        .from("quotes")
        .update({
          ...update,
          updated_at: new Date().toISOString(),
        })
        .eq("id", update.id);

      if (updateError) throw updateError;

      processed++;
    } catch (error) {
      errors++;
      errorDetails.push({ update, error: error.message });
    }
  }

  return { processed, errors, error_details: errorDetails };
}

