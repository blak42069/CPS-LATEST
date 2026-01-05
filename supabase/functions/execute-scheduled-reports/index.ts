import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface ScheduledReport {
  id: string;
  name: string;
  report_type: string;
  frequency: string;
  day_of_week: number | null;
  day_of_month: number | null;
  time_of_day: string;
  recipients: string[];
  parameters: Record<string, any>;
  format: string;
  is_active: boolean;
  next_run_at: string | null;
  last_run_at: string | null;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Verify authorization (should be called by cron service with secret)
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

    // Initialize Supabase client with service role key
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log("Checking for due scheduled reports...");

    // Query for due reports (next_run_at <= NOW() and is_active = true)
    const now = new Date().toISOString();
    const { data: dueReports, error: queryError } = await supabase
      .from("scheduled_reports")
      .select("*")
      .eq("is_active", true)
      .lte("next_run_at", now)
      .order("next_run_at", { ascending: true });

    if (queryError) {
      console.error("Error querying scheduled reports:", queryError);
      throw queryError;
    }

    if (!dueReports || dueReports.length === 0) {
      console.log("No due reports found");
      return new Response(
        JSON.stringify({
          success: true,
          message: "No due reports found",
          processed: 0,
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    console.log(`Found ${dueReports.length} due report(s)`);

    const results = [];
    const supabaseFunctionsUrl = `${supabaseUrl}/functions/v1`;

    // Process each due report
    for (const report of dueReports as ScheduledReport[]) {
      try {
        console.log(`Processing report: ${report.name} (${report.id})`);

        // Get date range from parameters
        const params = report.parameters || {};
        const startDate = params.start_date
          ? new Date(params.start_date)
          : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000); // 30 days ago
        const endDate = params.end_date
          ? new Date(params.end_date)
          : new Date();

        // Generate report files
        let excelBase64: string | null = null;
        let pdfBase64: string | null = null;

        if (report.format === "excel" || report.format === "both") {
          console.log(`Generating Excel for ${report.report_type}...`);
          const excelResponse = await fetch(
            `${supabaseFunctionsUrl}/generate-excel-report`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${supabaseServiceKey}`,
              },
              body: JSON.stringify({
                report_type: report.report_type,
                start_date: startDate.toISOString(),
                end_date: endDate.toISOString(),
                parameters: params,
              }),
            }
          );

          if (excelResponse.ok) {
            const excelData = await excelResponse.json();
            excelBase64 = excelData.base64;
          } else {
            console.error(
              `Failed to generate Excel: ${excelResponse.statusText}`
            );
          }
        }

        if (report.format === "pdf" || report.format === "both") {
          console.log(`Generating PDF for ${report.report_type}...`);
          const pdfResponse = await fetch(
            `${supabaseFunctionsUrl}/generate-pdf-report`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${supabaseServiceKey}`,
              },
              body: JSON.stringify({
                report_type: report.report_type,
                start_date: startDate.toISOString(),
                end_date: endDate.toISOString(),
                parameters: params,
              }),
            }
          );

          if (pdfResponse.ok) {
            const pdfData = await pdfResponse.json();
            pdfBase64 = pdfData.base64;
          } else {
            console.error(`Failed to generate PDF: ${pdfResponse.statusText}`);
          }
        }

        // Send email with attachments
        const emailPayload: any = {
          to: report.recipients,
          subject: `Scheduled Report: ${report.name}`,
          html: `
            <h2>Scheduled Report: ${report.name}</h2>
            <p>Your scheduled ${report.report_type} report is ready and attached.</p>
            <p><strong>Report Period:</strong> ${startDate.toLocaleDateString()} to ${endDate.toLocaleDateString()}</p>
            <p>This is an automated report from CPS Smart Central.</p>
          `,
          type: "report",
        };

        if (excelBase64) {
          emailPayload.attachments = emailPayload.attachments || [];
          emailPayload.attachments.push({
            filename: `${report.name.replace(/\s+/g, "_")}.xlsx`,
            content: excelBase64,
            contentType:
              "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
          });
        }

        if (pdfBase64) {
          emailPayload.attachments = emailPayload.attachments || [];
          emailPayload.attachments.push({
            filename: `${report.name.replace(/\s+/g, "_")}.pdf`,
            content: pdfBase64,
            contentType: "application/pdf",
          });
        }

        const emailResponse = await fetch(
          `${supabaseFunctionsUrl}/send-email`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              Authorization: `Bearer ${supabaseServiceKey}`,
            },
            body: JSON.stringify(emailPayload),
          }
        );

        if (!emailResponse.ok) {
          throw new Error(`Failed to send email: ${emailResponse.statusText}`);
        }

        // Calculate next run time
        const nextRunAt = calculateNextRunTime(
          report.frequency,
          report.day_of_week,
          report.day_of_month,
          report.time_of_day
        );

        // Update report with last run time and next run time
        const { error: updateError } = await supabase
          .from("scheduled_reports")
          .update({
            last_run_at: now,
            next_run_at: nextRunAt.toISOString(),
            last_run_status: "success",
            run_count: (report.run_count || 0) + 1,
            updated_at: now,
          })
          .eq("id", report.id);

        if (updateError) {
          console.error(`Error updating report ${report.id}:`, updateError);
        }

        results.push({
          report_id: report.id,
          report_name: report.name,
          status: "success",
        });

        console.log(`Successfully processed report: ${report.name}`);
      } catch (error) {
        console.error(`Error processing report ${report.id}:`, error);

        // Update report with error status
        await supabase
          .from("scheduled_reports")
          .update({
            last_run_status: "failed",
            updated_at: now,
          })
          .eq("id", report.id);

        results.push({
          report_id: report.id,
          report_name: report.name,
          status: "error",
          error: error.message,
        });
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: `Processed ${results.length} report(s)`,
        results,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error executing scheduled reports:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to execute scheduled reports",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

function calculateNextRunTime(
  frequency: string,
  dayOfWeek: number | null,
  dayOfMonth: number | null,
  timeOfDay: string
): Date {
  const now = new Date();
  const [hours, minutes] = timeOfDay.split(":").map(Number);

  let next = new Date(now);
  next.setHours(hours, minutes, 0, 0);

  switch (frequency) {
    case "daily":
      if (next <= now) {
        next.setDate(next.getDate() + 1);
      }
      break;

    case "weekly":
      if (dayOfWeek === null) {
        throw new Error("Day of week required for weekly schedule");
      }
      // Calculate days until target day (0 = Sunday, 6 = Saturday)
      const currentDay = now.getDay();
      let daysUntilTarget = dayOfWeek - currentDay;
      if (daysUntilTarget < 0 || (daysUntilTarget === 0 && next <= now)) {
        daysUntilTarget += 7;
      }
      next.setDate(next.getDate() + daysUntilTarget);
      break;

    case "monthly":
      if (dayOfMonth === null) {
        throw new Error("Day of month required for monthly schedule");
      }
      next.setDate(dayOfMonth);
      if (next <= now) {
        next.setMonth(next.getMonth() + 1);
        // Handle month-end edge cases
        if (next.getDate() !== dayOfMonth) {
          next.setDate(0); // Last day of previous month
        }
      }
      break;

    default:
      throw new Error(`Unknown frequency: ${frequency}`);
  }

  return next;
}

