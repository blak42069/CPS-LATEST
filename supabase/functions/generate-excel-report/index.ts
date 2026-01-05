import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
// Using SheetJS for Excel generation - using unpkg CDN
const XLSX_MODULE = await import("https://unpkg.com/xlsx@0.20.0/xlsx.mjs");
const XLSX = XLSX_MODULE.default || XLSX_MODULE;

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

    console.log(`Generating Excel report: ${request.report_type}`);

    // Fetch report data based on type
    let reportData: any;
    let reportTitle: string;
    let worksheetData: any[][];

    switch (request.report_type) {
      case "sales":
        reportData = await generateSalesReportData(
          supabase,
          request.start_date,
          request.end_date,
          request.parameters
        );
        reportTitle = "Sales Report";
        worksheetData = createSalesWorksheet(reportData);
        break;

      case "revenue":
        reportData = await generateRevenueReportData(
          supabase,
          request.start_date,
          request.end_date,
          request.parameters
        );
        reportTitle = "Revenue Report";
        worksheetData = createRevenueWorksheet(reportData);
        break;

      case "conversion":
        reportData = await generateConversionReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Quote Conversion Report";
        worksheetData = createConversionWorksheet(reportData);
        break;

      case "clients":
        reportData = await generateClientReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Client Statistics";
        worksheetData = createClientWorksheet(reportData);
        break;

      case "items":
        reportData = await generateItemReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "Item Performance Report";
        worksheetData = createItemWorksheet(reportData);
        break;

      case "inventory":
        reportData = await generateInventoryReportData(supabase);
        reportTitle = "Inventory Report";
        worksheetData = createInventoryWorksheet(reportData);
        break;

      case "user_activity":
        reportData = await generateUserActivityReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "User Activity Report";
        worksheetData = createUserActivityWorksheet(reportData);
        break;

      case "user_performance":
        reportData = await generateUserPerformanceReportData(
          supabase,
          request.start_date,
          request.end_date
        );
        reportTitle = "User Performance Report";
        worksheetData = createUserPerformanceWorksheet(reportData);
        break;

      default:
        throw new Error(`Unknown report type: ${request.report_type}`);
    }

    // Create workbook
    const workbook = XLSX.utils.book_new();
    const worksheet = XLSX.utils.aoa_to_sheet(worksheetData);

    // Set column widths
    worksheet["!cols"] = worksheetData[0]?.map((_, i) => ({
      wch: Math.max(15, Math.min(30, worksheetData.reduce((max, row) => {
        const cell = row[i];
        return Math.max(max, cell ? String(cell).length : 0);
      }, 0))),
    })) || [];

    XLSX.utils.book_append_sheet(workbook, worksheet, reportTitle);

    // Generate Excel file
    const excelBuffer = XLSX.write(workbook, {
      type: "array",
      bookType: "xlsx",
    });

    // Convert to base64
    const base64 = btoa(
      String.fromCharCode(...new Uint8Array(excelBuffer))
    );

    return new Response(
      JSON.stringify({
        success: true,
        base64,
        filename: `${reportTitle.replace(/\s+/g, "_")}.xlsx`,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error generating Excel report:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to generate Excel report",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

// Helper functions to fetch report data (same as PDF function)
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

// Worksheet creation functions
function createSalesWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["Sales Report Summary"],
    [],
    ["Total Revenue", `R ${data.totalRevenue?.toFixed(2) || 0}`],
    ["Total Quotes", data.totalQuotes || 0],
    ["Total Invoices", data.totalInvoices || 0],
    [],
    ["Quote Details"],
    ["Document Number", "Client", "Date", "Type", "Total Amount"],
  ];

  if (data.quotes && Array.isArray(data.quotes)) {
    data.quotes.forEach((quote: any) => {
      rows.push([
        quote.doc_number || "",
        quote.client_name || "",
        quote.date || "",
        quote.document_type || "",
        `R ${parseFloat(quote.total_amount || 0).toFixed(2)}`,
      ]);
    });
  }

  return rows;
}

function createRevenueWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["Revenue Report Summary"],
    [],
    ["Total Revenue", `R ${data.totalRevenue?.toFixed(2) || 0}`],
    ["Total Orders", data.totalOrders || 0],
    ["Average Order Value", `R ${data.averageOrderValue?.toFixed(2) || 0}`],
    [],
    ["Invoice Details"],
    ["Document Number", "Client", "Date", "Total Amount"],
  ];

  if (data.invoices && Array.isArray(data.invoices)) {
    data.invoices.forEach((invoice: any) => {
      rows.push([
        invoice.doc_number || "",
        invoice.client_name || "",
        invoice.date || "",
        `R ${parseFloat(invoice.total_amount || 0).toFixed(2)}`,
      ]);
    });
  }

  return rows;
}

function createConversionWorksheet(data: any): any[][] {
  return [
    ["Quote Conversion Report"],
    [],
    ["Total Quotes", data.totalQuotes || 0],
    ["Converted Quotes", data.convertedQuotes || 0],
    ["Conversion Rate", `${data.conversionRate?.toFixed(2) || 0}%`],
  ];
}

function createClientWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["Client Statistics"],
    [],
    ["Total Clients", data.totalClients || 0],
    ["Active Clients", data.activeClients || 0],
    [],
    ["Client Details"],
    ["Name", "Code", "Email", "Phone", "Address"],
  ];

  if (data.clients && Array.isArray(data.clients)) {
    data.clients.forEach((client: any) => {
      rows.push([
        client.name || "",
        client.client_code || "",
        client.email || "",
        client.phone || "",
        client.address || "",
      ]);
    });
  }

  return rows;
}

function createItemWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["Item Performance Report"],
    [],
    ["Total Items", data.totalItems || 0],
    [],
    ["Item Details"],
    ["Code", "Description", "Supplier", "Unit Price", "Usage Count"],
  ];

  if (data.items && Array.isArray(data.items)) {
    data.items.forEach((item: any) => {
      rows.push([
        item.supplier_code || "",
        item.description || "",
        item.supplier_name || "",
        `R ${parseFloat(item.unit_price || 0).toFixed(2)}`,
        data.itemUsage?.[item.supplier_code] || 0,
      ]);
    });
  }

  return rows;
}

function createInventoryWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["Inventory Report"],
    [],
    ["Total Items", data.totalItems || 0],
    [],
    ["Item Details"],
    ["Code", "Description", "Supplier", "Unit Price"],
  ];

  if (data.items && Array.isArray(data.items)) {
    data.items.forEach((item: any) => {
      rows.push([
        item.supplier_code || "",
        item.description || "",
        item.supplier_name || "",
        `R ${parseFloat(item.unit_price || 0).toFixed(2)}`,
      ]);
    });
  }

  return rows;
}

function createUserActivityWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["User Activity Report"],
    [],
    ["Total Activities", data.totalActivities || 0],
    [],
    ["Activity Details"],
    ["Date", "Table", "Operation", "User ID"],
  ];

  if (data.activities && Array.isArray(data.activities)) {
    data.activities.forEach((activity: any) => {
      rows.push([
        activity.created_at || "",
        activity.table_name || "",
        activity.operation || "",
        activity.changed_by || "",
      ]);
    });
  }

  return rows;
}

function createUserPerformanceWorksheet(data: any): any[][] {
  const rows: any[][] = [
    ["User Performance Report"],
    [],
    ["User", "Quotes Created", "Total Revenue"],
  ];

  if (data.userStats && Array.isArray(data.userStats)) {
    data.userStats.forEach((stat: any) => {
      rows.push([
        stat.userId || "",
        stat.quoteCount || 0,
        `R ${parseFloat(stat.totalRevenue || 0).toFixed(2)}`,
      ]);
    });
  }

  return rows;
}

