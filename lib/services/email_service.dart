import 'package:http/http.dart' as http;
import 'dart:convert';
import '../utils/supabase_config.dart';
import '../utils/logger.dart';
import '../utils/error_handler.dart';

/// Email service for sending professional emails via Supabase
class EmailService {
  static final Logger _logger = Logger.getLogger('EmailService');

  /// Send approval email to user
  /// Uses Supabase Edge Function to send emails
  Future<void> sendApprovalEmail(
    String userEmail,
    String firstName,
    String lastName,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Sending approval email to $userEmail');

      // Create professional HTML email body
      final htmlBody = _buildApprovalEmailHtml(firstName, lastName, userEmail);

      // Call Supabase Edge Function to send email
      // Note: You'll need to create this Edge Function in Supabase
      final response = await http.post(
        Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/send-email'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        body: jsonEncode({
          'to': userEmail,
          'subject': 'Your CPS Smart Central App Access Has Been Approved',
          'html': htmlBody,
          'type': 'approval',
        }),
      );

      if (response.statusCode == 200) {
        _logger.i('Approval email sent successfully to $userEmail');
      } else {
        _logger.e('Failed to send approval email: ${response.body}');
        throw Exception(
          'Failed to send approval email: ${response.statusCode}',
        );
      }
    }, context: 'Sending approval email');
  }

  /// Send rejection email to user
  Future<void> sendRejectionEmail(
    String userEmail,
    String firstName,
    String lastName,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Sending rejection email to $userEmail');

      final htmlBody = _buildRejectionEmailHtml(firstName, lastName, userEmail);

      final response = await http.post(
        Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/send-email'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        body: jsonEncode({
          'to': userEmail,
          'subject': 'CPS Smart Central App Access Request',
          'html': htmlBody,
          'type': 'rejection',
        }),
      );

      if (response.statusCode == 200) {
        _logger.i('Rejection email sent successfully to $userEmail');
      } else {
        _logger.e('Failed to send rejection email: ${response.body}');
        throw Exception(
          'Failed to send rejection email: ${response.statusCode}',
        );
      }
    }, context: 'Sending rejection email');
  }

  /// Send scheduled report email with attachments
  Future<void> sendReportEmail({
    required List<String> recipients,
    required String reportName,
    required String reportType,
    List<int>? excelAttachment,
    List<int>? pdfAttachment,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Sending report email to ${recipients.length} recipients');

      final htmlBody = _buildReportEmailHtml(reportName, reportType);

      // Prepare attachments
      final attachments = <Map<String, dynamic>>[];

      if (excelAttachment != null) {
        attachments.add({
          'filename': '${reportName.replaceAll(' ', '_')}.xlsx',
          'content': base64Encode(excelAttachment),
          'contentType':
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        });
      }

      if (pdfAttachment != null) {
        attachments.add({
          'filename': '${reportName.replaceAll(' ', '_')}.pdf',
          'content': base64Encode(pdfAttachment),
          'contentType': 'application/pdf',
        });
      }

      final response = await http.post(
        Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/send-email'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        body: jsonEncode({
          'to': recipients,
          'subject': 'Scheduled Report: $reportName',
          'html': htmlBody,
          'attachments': attachments,
          'type': 'report',
        }),
      );

      if (response.statusCode == 200) {
        _logger.i('Report email sent successfully');
      } else {
        _logger.e('Failed to send report email: ${response.body}');
        throw Exception('Failed to send report email: ${response.statusCode}');
      }
    }, context: 'Sending report email');
  }

  /// Build HTML for report email
  String _buildReportEmailHtml(String reportName, String reportType) {
    final now = DateTime.now();
    final formattedDate =
        '${now.day}/${now.month}/${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            line-height: 1.6;
            color: #333;
            background-color: #f5f5f5;
            margin: 0;
            padding: 0;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background-color: #ffffff;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
            overflow: hidden;
        }
        .header {
            background: linear-gradient(135deg, #EF6C00 0%, #F57C00 100%);
            color: white;
            padding: 40px 20px;
            text-align: center;
        }
        .header h1 {
            margin: 0;
            font-size: 28px;
            font-weight: 600;
        }
        .content {
            padding: 40px 30px;
        }
        .report-info {
            background-color: #f9f9f9;
            padding: 20px;
            border-radius: 4px;
            margin: 20px 0;
            border-left: 4px solid #EF6C00;
        }
        .report-info h3 {
            color: #EF6C00;
            margin-top: 0;
            font-size: 16px;
        }
        .report-info p {
            margin: 8px 0;
            color: #555;
        }
        .message {
            font-size: 16px;
            color: #555;
            margin-bottom: 20px;
            line-height: 1.8;
        }
        .footer {
            background-color: #f5f5f5;
            padding: 20px;
            text-align: center;
            font-size: 12px;
            color: #999;
            border-top: 1px solid #eee;
        }
        .footer p {
            margin: 5px 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>📊 Scheduled Report</h1>
        </div>
        
        <div class="content">
            <div class="message">
                Your scheduled report is ready and attached to this email.
            </div>
            
            <div class="report-info">
                <h3>Report Details:</h3>
                <p><strong>Report Name:</strong> $reportName</p>
                <p><strong>Report Type:</strong> $reportType</p>
                <p><strong>Generated:</strong> $formattedDate</p>
            </div>
            
            <div class="message">
                The report is attached in the format(s) you specified. You can download and view the attachments to see the complete report data.
            </div>
            
            <div class="message">
                This is an automated scheduled report from CPS Smart Central.
            </div>
            
            <div class="message">
                <strong>Best regards,</strong><br>
                CPS Smart Central Reporting System
            </div>
        </div>
        
        <div class="footer">
            <p>© 2025 CPS Smart Central. All rights reserved.</p>
            <p>This is an automated message from a scheduled report.</p>
        </div>
    </div>
</body>
</html>
''';
  }

  /// Build professional HTML for approval email
  String _buildApprovalEmailHtml(
    String firstName,
    String lastName,
    String userEmail,
  ) {
    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            line-height: 1.6;
            color: #333;
            background-color: #f5f5f5;
            margin: 0;
            padding: 0;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background-color: #ffffff;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
            overflow: hidden;
        }
        .header {
            background: linear-gradient(135deg, #EF6C00 0%, #F57C00 100%);
            color: white;
            padding: 40px 20px;
            text-align: center;
        }
        .header h1 {
            margin: 0;
            font-size: 28px;
            font-weight: 600;
        }
        .content {
            padding: 40px 30px;
        }
        .greeting {
            font-size: 18px;
            font-weight: 600;
            color: #333;
            margin-bottom: 20px;
        }
        .message {
            font-size: 16px;
            color: #555;
            margin-bottom: 20px;
            line-height: 1.8;
        }
        .highlight {
            background-color: #FFF3E0;
            border-left: 4px solid #EF6C00;
            padding: 15px;
            margin: 20px 0;
            border-radius: 4px;
        }
        .highlight-text {
            color: #E65100;
            font-weight: 600;
        }
        .benefits {
            background-color: #f9f9f9;
            padding: 20px;
            border-radius: 4px;
            margin: 20px 0;
        }
        .benefits h3 {
            color: #EF6C00;
            margin-top: 0;
            font-size: 16px;
        }
        .benefits ul {
            margin: 10px 0;
            padding-left: 20px;
        }
        .benefits li {
            margin: 8px 0;
            color: #555;
        }
        .cta-button {
            display: inline-block;
            background-color: #EF6C00;
            color: white;
            padding: 14px 32px;
            text-decoration: none;
            border-radius: 4px;
            font-weight: 600;
            margin: 20px 0;
            font-size: 16px;
        }
        .cta-button:hover {
            background-color: #E65100;
        }
        .footer {
            background-color: #f5f5f5;
            padding: 20px;
            text-align: center;
            font-size: 12px;
            color: #999;
            border-top: 1px solid #eee;
        }
        .footer p {
            margin: 5px 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🎉 Access Approved!</h1>
        </div>
        
        <div class="content">
            <div class="greeting">
                Hello $firstName,
            </div>
            
            <div class="message">
                Great news! Your request to access the <span class="highlight-text">CPS Smart Central</span> app has been <span class="highlight-text">approved</span>.
            </div>
            
            <div class="highlight">
                <strong>You can now login to CPS Smart Central and start improving your everyday work-related tasks!</strong>
            </div>
            
            <div class="message">
                The CPS Smart Central app is designed to streamline your workflow and help you work more efficiently. With this powerful tool, you'll be able to:
            </div>
            
            <div class="benefits">
                <h3>Key Features:</h3>
                <ul>
                    <li>✓ Create and manage professional quotes</li>
                    <li>✓ Generate invoices with ease</li>
                    <li>✓ Track your clients and projects</li>
                    <li>✓ Manage inventory and items</li>
                    <li>✓ Access your data across all devices (Web, Windows, Android, iOS)</li>
                </ul>
            </div>
            
            <div style="text-align: center;">
                <a href="https://cps-smart-central.app" class="cta-button">Login to CPS Smart Central</a>
            </div>
            
            <div class="message">
                <strong>Login Details:</strong><br>
                • Email: $userEmail<br>
                • Use your 4-digit PIN that you provided during registration
            </div>
            
            <div class="message">
                If you have any questions or need assistance, please don't hesitate to reach out to our support team.
            </div>
            
            <div class="message">
                Welcome to the CPS Smart Central family!<br>
                <strong>Best regards,</strong><br>
                The CPS Smart Central Team
            </div>
        </div>
        
        <div class="footer">
            <p>© 2025 CPS Smart Central. All rights reserved.</p>
            <p>This is an automated message. Please do not reply to this email.</p>
        </div>
    </div>
</body>
</html>
''';
  }

  /// Generic method to send email with custom HTML body
  Future<void> sendEmail({
    required String to,
    required String subject,
    required String htmlBody,
    String type = 'general',
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Sending email to $to');

      final response = await http.post(
        Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/send-email'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        body: jsonEncode({
          'to': to,
          'subject': subject,
          'html': htmlBody,
          'type': type,
        }),
      );

      if (response.statusCode == 200) {
        _logger.i('Email sent successfully to $to');
      } else {
        _logger.e('Failed to send email: ${response.body}');
        throw Exception('Failed to send email: ${response.statusCode}');
      }
    }, context: 'Sending email');
  }

  /// Build professional HTML for rejection email
  String _buildRejectionEmailHtml(
    String firstName,
    String lastName,
    String userEmail,
  ) {
    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            line-height: 1.6;
            color: #333;
            background-color: #f5f5f5;
            margin: 0;
            padding: 0;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background-color: #ffffff;
            border-radius: 8px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
            overflow: hidden;
        }
        .header {
            background: linear-gradient(135deg, #757575 0%, #616161 100%);
            color: white;
            padding: 40px 20px;
            text-align: center;
        }
        .header h1 {
            margin: 0;
            font-size: 28px;
            font-weight: 600;
        }
        .content {
            padding: 40px 30px;
        }
        .greeting {
            font-size: 18px;
            font-weight: 600;
            color: #333;
            margin-bottom: 20px;
        }
        .message {
            font-size: 16px;
            color: #555;
            margin-bottom: 20px;
            line-height: 1.8;
        }
        .highlight-box {
            background-color: #f9f9f9;
            border-left: 4px solid #757575;
            padding: 15px;
            margin: 20px 0;
            border-radius: 4px;
        }
        .admin-contact {
            background-color: #FFF3E0;
            border-left: 4px solid #FF9800;
            padding: 15px;
            margin: 20px 0;
            border-radius: 4px;
        }
        .admin-contact strong {
            color: #E65100;
        }
        .footer {
            background-color: #f5f5f5;
            padding: 20px;
            text-align: center;
            font-size: 12px;
            color: #999;
            border-top: 1px solid #eee;
        }
        .footer p {
            margin: 5px 0;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>CPS Smart Central Access Request</h1>
        </div>

        <div class="content">
            <div class="greeting">
                Hello $firstName,
            </div>

            <div class="message">
                We're sorry, but your request to use the CPS Smart Central app has been rejected. This might be because you're not part of the organisation or various other reasons.
            </div>

            <div class="admin-contact">
                <strong>If you feel that this was a mistake,</strong> please write an email to the administrator at <strong>jjb@cprotections.co.za</strong> and explain to them why you think this was a mistake. They will review your request and get back to you.
            </div>

            <div class="message">
                We appreciate your understanding.
            </div>

            <div class="message">
                <strong>Regards,</strong><br>
                CPS Smart Central Team
            </div>
        </div>

        <div class="footer">
            <p>© 2025 CPS Smart Central. All rights reserved.</p>
            <p>This is an automated message. Please do not reply to this email.</p>
        </div>
    </div>
</body>
</html>
''';
  }
}
