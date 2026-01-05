import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { SMTPClient } from "https://deno.land/x/denomailer@1.6.0/mod.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface EmailAttachment {
  filename: string;
  content: string; // base64 encoded
  contentType: string;
}

interface EmailRequest {
  to: string | string[];
  subject: string;
  html: string;
  type: "approval" | "rejection" | "pin_reset" | "password_reset" | "general" | "report";
  attachments?: EmailAttachment[];
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const emailRequest: EmailRequest = await req.json();

    // Validate required fields
    if (!emailRequest.to || !emailRequest.subject || !emailRequest.html) {
      return new Response(
        JSON.stringify({
          error: "Missing required fields: to, subject, html",
        }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get SMTP configuration from environment variables
    const smtpHost = Deno.env.get("SMTP_HOST");
    const smtpPort = parseInt(Deno.env.get("SMTP_PORT") || "465");
    const smtpUser = Deno.env.get("SMTP_USER");
    const smtpPassword = Deno.env.get("SMTP_PASSWORD");
    const fromEmail = Deno.env.get("FROM_EMAIL") || smtpUser;
    const fromName = Deno.env.get("FROM_NAME") || "CPS Smart Central";

    // Debug: Log environment variable status (without sensitive data)
    console.log("SMTP Config Check:", {
      host: smtpHost ? "✓ SET" : "✗ MISSING",
      port: smtpPort,
      user: smtpUser ? "✓ SET" : "✗ MISSING",
      password: smtpPassword ? "✓ SET" : "✗ MISSING",
      fromEmail: fromEmail ? "✓ SET" : "✗ MISSING",
      fromName: fromName,
    });

    // Validate SMTP configuration
    if (!smtpHost || !smtpUser || !smtpPassword) {
      console.error("Missing SMTP configuration");
      return new Response(
        JSON.stringify({
          error: "Email service not properly configured",
          details: {
            SMTP_HOST: !!smtpHost,
            SMTP_USER: !!smtpUser,
            SMTP_PASSWORD: !!smtpPassword,
          },
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Create SMTP client using denomailer (compatible with Supabase Edge Functions)
    const client = new SMTPClient({
      connection: {
        hostname: smtpHost,
        port: smtpPort,
        tls: smtpPort === 465, // Port 465 uses TLS from start
        auth: {
          username: smtpUser,
          password: smtpPassword,
        },
      },
    });

    // Prepare recipients (handle both string and array)
    const recipients = Array.isArray(emailRequest.to)
      ? emailRequest.to
      : [emailRequest.to];

    // Prepare email content
    const emailContent: any = {
      from: `${fromName} <${fromEmail}>`,
      to: recipients,
      subject: emailRequest.subject,
      content: emailRequest.html,
      html: emailRequest.html,
    };

    // Add attachments if provided
    if (emailRequest.attachments && emailRequest.attachments.length > 0) {
      emailContent.attachments = emailRequest.attachments.map((att) => ({
        filename: att.filename,
        content: Uint8Array.from(atob(att.content), (c) => c.charCodeAt(0)),
        contentType: att.contentType,
      }));
    }

    // Send email
    await client.send(emailContent);

    // Close connection
    await client.close();

    console.log(`Email sent successfully to ${emailRequest.to}`);

    return new Response(
      JSON.stringify({
        success: true,
        message: `Email sent successfully to ${emailRequest.to}`,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error sending email:", error);

    return new Response(
      JSON.stringify({
        error: error.message || "Failed to send email",
        details: error.stack,
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
