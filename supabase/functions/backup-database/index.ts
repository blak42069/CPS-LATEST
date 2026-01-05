import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Verify authorization
    const authHeader = req.headers.get("Authorization");
    const cronSecret = Deno.env.get("CRON_SECRET");

    if (cronSecret && authHeader !== `Bearer ${cronSecret}`) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log("Starting database backup...");

    const backupData: Record<string, any> = {
      timestamp: new Date().toISOString(),
      version: "1.0",
      tables: {},
    };

    // List of critical tables to backup
    const criticalTables = [
      "users",
      "clients",
      "items",
      "quotes",
      "quote_items",
      "categories",
      "subcategories",
      "company_settings",
      "tax_settings",
      "document_templates",
      "user_preferences",
      "custom_roles",
      "user_permissions",
    ];

    // Export each table
    for (const tableName of criticalTables) {
      try {
        const { data, error } = await supabase.from(tableName).select("*");

        if (error) {
          console.error(`Error backing up ${tableName}:`, error);
          backupData.tables[tableName] = { error: error.message };
        } else {
          backupData.tables[tableName] = {
            count: data?.length || 0,
            data: data || [],
          };
          console.log(`Backed up ${tableName}: ${data?.length || 0} records`);
        }
      } catch (error) {
        console.error(`Error backing up ${tableName}:`, error);
        backupData.tables[tableName] = { error: error.message };
      }
    }

    // Compress backup data
    const backupJson = JSON.stringify(backupData);
    const backupBytes = new TextEncoder().encode(backupJson);
    const compressed = await compressData(backupBytes);

    // Upload to Supabase Storage
    const backupFileName = `backup_${new Date().toISOString().split("T")[0]}_${Date.now()}.json.gz`;
    const { data: uploadData, error: uploadError } = await supabase.storage
      .from("backups")
      .upload(backupFileName, compressed, {
        contentType: "application/gzip",
        upsert: false,
      });

    if (uploadError) {
      console.error("Error uploading backup:", uploadError);
      // Try to create bucket if it doesn't exist
      await supabase.storage.createBucket("backups", {
        public: false,
        fileSizeLimit: 52428800, // 50MB
      });
    }

    // Upload to Microsoft OneDrive (if configured)
    const oneDriveToken = Deno.env.get("ONEDRIVE_ACCESS_TOKEN");
    const oneDriveFolderId = Deno.env.get("ONEDRIVE_FOLDER_ID");

    if (oneDriveToken && oneDriveFolderId) {
      try {
        await uploadToOneDrive(
          oneDriveToken,
          oneDriveFolderId,
          backupFileName,
          compressed
        );
        console.log("Backup uploaded to OneDrive");
      } catch (error) {
        console.error("Error uploading to OneDrive:", error);
      }
    }

    // Clean up old backups (keep last 30 days)
    await cleanupOldBackups(supabase);

    // Send backup confirmation email
    const supabaseFunctionsUrl = `${supabaseUrl}/functions/v1`;
    await fetch(`${supabaseFunctionsUrl}/send-email`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${supabaseServiceKey}`,
      },
      body: JSON.stringify({
        to: Deno.env.get("BACKUP_NOTIFICATION_EMAIL") || "",
        subject: "Database Backup Completed",
        html: `
          <h2>Database Backup Completed</h2>
          <p>Backup file: ${backupFileName}</p>
          <p>Timestamp: ${backupData.timestamp}</p>
          <p>Total tables backed up: ${Object.keys(backupData.tables).length}</p>
        `,
        type: "general",
      }),
    });

    return new Response(
      JSON.stringify({
        success: true,
        message: "Database backup completed",
        filename: backupFileName,
        timestamp: backupData.timestamp,
        tables_backed_up: Object.keys(backupData.tables).length,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in database backup:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to backup database",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

async function compressData(data: Uint8Array): Promise<Uint8Array> {
  // Simple compression using gzip
  const stream = new CompressionStream("gzip");
  const writer = stream.writable.getWriter();
  const reader = stream.readable.getReader();

  writer.write(data);
  writer.close();

  const chunks: Uint8Array[] = [];
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    chunks.push(value);
  }

  const totalLength = chunks.reduce((sum, chunk) => sum + chunk.length, 0);
  const result = new Uint8Array(totalLength);
  let offset = 0;
  for (const chunk of chunks) {
    result.set(chunk, offset);
    offset += chunk.length;
  }

  return result;
}

async function uploadToOneDrive(
  accessToken: string,
  folderId: string,
  fileName: string,
  data: Uint8Array
) {
  const uploadUrl = `https://graph.microsoft.com/v1.0/me/drive/items/${folderId}:/${fileName}:/content`;

  const response = await fetch(uploadUrl, {
    method: "PUT",
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/gzip",
    },
    body: data,
  });

  if (!response.ok) {
    throw new Error(`OneDrive upload failed: ${response.statusText}`);
  }

  return await response.json();
}

async function cleanupOldBackups(supabase: any) {
  const thirtyDaysAgo = new Date();
  thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

  try {
    const { data: files, error } = await supabase.storage
      .from("backups")
      .list();

    if (error) {
      console.error("Error listing backup files:", error);
      return;
    }

    if (!files || files.length === 0) return;

    // Delete files older than 30 days
    for (const file of files) {
      const fileDate = new Date(file.created_at);
      if (fileDate < thirtyDaysAgo) {
        await supabase.storage.from("backups").remove([file.name]);
        console.log(`Deleted old backup: ${file.name}`);
      }
    }
  } catch (error) {
    console.error("Error cleaning up old backups:", error);
  }
}

