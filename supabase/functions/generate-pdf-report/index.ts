import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { PDFDocument, rgb, StandardFonts } from "https://esm.sh/pdf-lib@1.17.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface ReportRequest {
  report_type: string;
  start_date: string;
  end_date: string;
  parameters?: Record<string, any>;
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

    const request: ReportRequest = await req.json();

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    console.log(`Generating PDF report: ${request.report_type}`);

    // Fetch report data based on type
    let reportData: any;
    let reportTitle: string;

    switch (request.report_type) {
      case "sales":
        reportData = await generateSalesReportData(
          supabase,
          request.start_date,
          request.end_date,
          request.parameters
        );
        reportTitle = "Sales Report";
        break;

      case "revenue":
        reportData = await generateRevenueReportData(
          supabase,
          request.start_date,
          request.end_date,
          request.parameters
        );
        reportTitle = "Revenue Report";
        break;

      case "conversion":
        reportData = await generateConversionReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Quote Conversion Report";
        break;

      case "clients":
        reportData = await generateClientReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Client Statistics";
        break;

      case "items":
        reportData = await generateItemReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Item Performance Report";
        break;

      case "inventory":
        reportData = await generateInventoryReportData(supabase);
        reportTitle = "Inventory Report";
        break;

      case "user_activity":
        reportData = await generateUserActivityReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "User Activity Report";
        break;

      case "user_performance":
        reportData = await generateUserPerformanceReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "User Performance Report";
        break;

      default:
        throw new Error(`Unknown report type: ${request.report_type}`);
    }

    // Generate PDF
    const pdfBytes = await createPDFReport(reportTitle, reportData, {
      startDate: request.start_date,
      endDate: request.end_date,
    });

    // Convert to base64
    const base64 = btoa(
      String.fromCharCode(...new Uint8Array(pdfBytes))
    );

    return new Response(
      JSON.stringify({
        success: true,
        base64,
        filename: `${reportTitle.replace(/\s+/g, "_")}.pdf`,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error generating PDF report:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to generate PDF report",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

// Helper functions to fetch report data
async function generateSalesReportData(
  supabase: any,
  startDate: string,
  endDate: string,
  parameters?: Record<string, any>
) {
  const { data, error } = await supabase.rpc("get_quotes_with_items", {
    p_start_date: startDate,
    p_end_date: endDate,
  });

  if (error) throw error;

  const quotes = data || [];
  const totalRevenue = quotes.reduce(
    (sum: number, q: any) => sum + (parseFloat(q.total_amount) || 0),
    0
  );

  return {
    totalRevenue,
    totalQuotes: quotes.length,
    totalInvoices: quotes.filter((q: any) => q.document_type === "invoice")
      .length,
    quotes,
  };
}

async function generateRevenueReportData(
  supabase: any,
  startDate: string,
  endDate: string,
  parameters?: Record<string, any>
) {
  const { data, error } = await supabase.rpc("get_quotes_with_items", {
    p_start_date: startDate,
    p_end_date: endDate,
    p_document_type: "invoice",
  });

  if (error) throw error;

  const invoices = data || [];
  const totalRevenue = invoices.reduce(
    (sum: number, inv: any) => sum + (parseFloat(inv.total_amount) || 0),
    0
  );

  return {
    totalRevenue,
    totalOrders: invoices.length,
    averageOrderValue: invoices.length > 0 ? totalRevenue / invoices.length : 0,
    invoices,
  };
}

async function generateConversionReportData(
  supabase: any,
  startDate: string,
  endDate: string
) {
  const { data, error } = await supabase.rpc("get_quotes_with_items", {
    p_start_date: startDate,
    p_end_date: endDate,
  });

  if (error) throw error;

  const quotes = data || [];
  const totalQuotes = quotes.length;
  const convertedQuotes = quotes.filter(
    (q: any) => q.document_type === "invoice"
  ).length;

  return {
    totalQuotes,
    convertedQuotes,
    conversionRate:
      totalQuotes > 0 ? (convertedQuotes / totalQuotes) * 100 : 0,
    quotes,
  };
}

async function generateClientReportData(
  supabase: any,
  startDate: string,
  endDate: string
) {
  const { data: clients, error: clientsError } = await supabase
    .from("clients")
    .select("*");

  if (clientsError) throw clientsError;

  const { data: quotes, error: quotesError } = await supabase.rpc(
    "get_quotes_with_items",
    {
      p_start_date: startDate,
      p_end_date: endDate,
    }
  );

  if (quotesError) throw quotesError;

  const activeClientIds = new Set(
    quotes.map((q: any) => q.client_id || q.cust_code)
  );

  return {
    totalClients: clients?.length || 0,
    activeClients: activeClientIds.size,
    clients: clients || [],
  };
}

async function generateItemReportData(
  supabase: any,
  startDate: string,
  endDate: string
) {
  const { data: items, error: itemsError } = await supabase
    .from("items")
    .select("*");

  if (itemsError) throw itemsError;

  const { data: quotes, error: quotesError } = await supabase.rpc(
    "get_quotes_with_items",
    {
      p_start_date: startDate,
      p_end_date: endDate,
    }
  );

  if (quotesError) throw quotesError;

  // Count item usage in quotes
  const itemUsage: Record<string, number> = {};
  quotes.forEach((q: any) => {
    if (q.items && Array.isArray(q.items)) {
      q.items.forEach((item: any) => {
        const itemCode = item.item_code || item.description;
        itemUsage[itemCode] = (itemUsage[itemCode] || 0) + 1;
      });
    }
  });

  return {
    totalItems: items?.length || 0,
    itemUsage,
    items: items || [],
  };
}

async function generateInventoryReportData(supabase: any) {
  const { data, error } = await supabase.from("items").select("*");

  if (error) throw error;

  return {
    totalItems: data?.length || 0,
    items: data || [],
  };
}

async function generateUserActivityReportData(
  supabase: any,
  startDate: string,
  endDate: string
) {
  const { data, error } = await supabase
    .from("audit_logs")
    .select("*")
    .gte("created_at", startDate)
    .lte("created_at", endDate)
    .order("created_at", { ascending: false });

  if (error) throw error;

  return {
    totalActivities: data?.length || 0,
    activities: data || [],
  };
}

async function generateUserPerformanceReportData(
  supabase: any,
  startDate: string,
  endDate: string
) {
  const { data: quotes, error: quotesError } = await supabase.rpc(
    "get_quotes_with_items",
    {
      p_start_date: startDate,
      p_end_date: endDate,
    }
  );

  if (quotesError) throw quotesError;

  // Group by user
  const userStats: Record<string, any> = {};
  quotes.forEach((q: any) => {
    const userId = q.created_by_user_id || q.created_by;
    if (!userStats[userId]) {
      userStats[userId] = {
        userId,
        quoteCount: 0,
        totalRevenue: 0,
      };
    }
    userStats[userId].quoteCount++;
    userStats[userId].totalRevenue += parseFloat(q.total_amount) || 0;
  });

  return {
    userStats: Object.values(userStats),
  };
}

// Create PDF document using pdf-lib
async function createPDFReport(
  title: string,
  data: any,
  options: { startDate: string; endDate: string }
): Promise<Uint8Array> {
  const pdfDoc = await PDFDocument.create();
  const page = pdfDoc.addPage([595, 842]); // A4 size
  const font = await pdfDoc.embedFont(StandardFonts.Helvetica);
  const boldFont = await pdfDoc.embedFont(StandardFonts.HelveticaBold);

  let y = 800;
  const margin = 50;
  const lineHeight = 20;
  const pageWidth = 595;
  const pageHeight = 842;

  // Title
  page.drawText(title, {
    x: margin,
    y,
    size: 24,
    font: boldFont,
    color: rgb(0.2, 0.2, 0.2),
  });
  y -= 40;

  // Date range
  const startDate = new Date(options.startDate);
  const endDate = new Date(options.endDate);
  page.drawText(
    `Period: ${startDate.toLocaleDateString()} - ${endDate.toLocaleDateString()}`,
    {
      x: margin,
      y,
      size: 12,
      font,
      color: rgb(0.4, 0.4, 0.4),
    }
  );
  y -= 30;

  // Report summary section
  page.drawText("Summary", {
    x: margin,
    y,
    size: 16,
    font: boldFont,
    color: rgb(0.2, 0.2, 0.2),
  });
  y -= 25;

  // Report data
  if (data.totalRevenue !== undefined) {
    page.drawText(`Total Revenue: R ${data.totalRevenue.toFixed(2)}`, {
      x: margin,
      y,
      size: 14,
      font: boldFont,
    });
    y -= lineHeight;
  }

  if (data.totalQuotes !== undefined) {
    page.drawText(`Total Quotes: ${data.totalQuotes}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  if (data.totalInvoices !== undefined) {
    page.drawText(`Total Invoices: ${data.totalInvoices}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  if (data.totalOrders !== undefined) {
    page.drawText(`Total Orders: ${data.totalOrders}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  if (data.averageOrderValue !== undefined) {
    page.drawText(
      `Average Order Value: R ${data.averageOrderValue.toFixed(2)}`,
      {
        x: margin,
        y,
        size: 12,
        font,
      }
    );
    y -= lineHeight;
  }

  if (data.conversionRate !== undefined) {
    page.drawText(
      `Conversion Rate: ${data.conversionRate.toFixed(2)}%`,
      {
        x: margin,
        y,
        size: 12,
        font,
      }
    );
    y -= lineHeight;
  }

  if (data.totalClients !== undefined) {
    page.drawText(`Total Clients: ${data.totalClients}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  if (data.activeClients !== undefined) {
    page.drawText(`Active Clients: ${data.activeClients}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  if (data.totalItems !== undefined) {
    page.drawText(`Total Items: ${data.totalItems}`, {
      x: margin,
      y,
      size: 12,
      font,
    });
    y -= lineHeight;
  }

  // Add details section if data exists
  if (data.quotes && data.quotes.length > 0 && y > 200) {
    y -= 20;
    page.drawText("Details", {
      x: margin,
      y,
      size: 16,
      font: boldFont,
      color: rgb(0.2, 0.2, 0.2),
    });
    y -= 20;

    // Table header
    page.drawText("Document #", { x: margin, y, size: 10, font: boldFont });
    page.drawText("Client", { x: margin + 120, y, size: 10, font: boldFont });
    page.drawText("Date", { x: margin + 250, y, size: 10, font: boldFont });
    page.drawText("Amount", {
      x: margin + 350,
      y,
      size: 10,
      font: boldFont,
    });
    y -= 15;

    // Draw a line
    page.drawLine({
      start: { x: margin, y },
      end: { x: pageWidth - margin, y },
      thickness: 1,
      color: rgb(0.8, 0.8, 0.8),
    });
    y -= 10;

    // Add first few quotes (limit to fit on page)
    const maxRows = Math.min(15, data.quotes.length);
    for (let i = 0; i < maxRows && y > 100; i++) {
      const quote = data.quotes[i];
      page.drawText(quote.doc_number || "", {
        x: margin,
        y,
        size: 9,
        font,
      });
      page.drawText(
        (quote.client_name || quote.cust_code || "").substring(0, 20),
        {
          x: margin + 120,
          y,
          size: 9,
          font,
        }
      );
      page.drawText(
        quote.date ? new Date(quote.date).toLocaleDateString() : "",
        {
          x: margin + 250,
          y,
          size: 9,
          font,
        }
      );
      page.drawText(`R ${parseFloat(quote.total_amount || 0).toFixed(2)}`, {
        x: margin + 350,
        y,
        size: 9,
        font,
      });
      y -= 12;
    }

    if (data.quotes.length > maxRows) {
      y -= 10;
      page.drawText(
        `... and ${data.quotes.length - maxRows} more items`,
        {
          x: margin,
          y,
          size: 9,
          font,
          color: rgb(0.5, 0.5, 0.5),
        }
      );
    }
  }

  // Footer
  page.drawText(
    `Generated: ${new Date().toLocaleString()} | CPS Smart Central`,
    {
      x: margin,
      y: 50,
      size: 10,
      font,
      color: rgb(0.5, 0.5, 0.5),
    }
  );

  return await pdfDoc.save();
}

