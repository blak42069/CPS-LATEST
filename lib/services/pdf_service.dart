import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import '../models/quote_model.dart';
import '../models/document_template_model.dart';
import '../screens/pdf_preview_screen.dart';
import '../services/document_template_service.dart';
import '../services/quote_service.dart';
import '../services/document_number_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/logger.dart';

class PdfService {
  final DocumentTemplateService _templateService = DocumentTemplateService();
  static final Logger _logger = Logger.getLogger('PdfService');

  // Replace template variables with actual quote data
  String _replaceVariables(String text, QuoteModel quote) {
    // Extract days from termsAndConditions to calculate valid_until date
    final days = Helpers.extractDaysFromTerms(quote.termsAndConditions);
    final validUntilDate = quote.date.add(Duration(days: days));

    return text
        .replaceAll('{{company_name}}', AppConstants.companyName)
        .replaceAll('{{company_email}}', AppConstants.companyEmail)
        .replaceAll('{{company_phone}}', AppConstants.companyPhone)
        .replaceAll('{{company_address}}', AppConstants.companyAddress)
        .replaceAll(
          '{{company_registration}}',
          AppConstants.companyRegistration,
        )
        .replaceAll('{{company_vat}}', '43629801')
        .replaceAll('{{document_number}}', quote.docNumber)
        .replaceAll('{{document_date}}', Helpers.formatDate(quote.date))
        .replaceAll('{{document_type}}', quote.documentType)
        .replaceAll('{{valid_until}}', Helpers.formatDate(validUntilDate))
        .replaceAll('{{client_name}}', quote.clientName)
        .replaceAll('{{client_email}}', quote.clientContactEmail)
        .replaceAll('{{client_phone}}', quote.clientContactPhone)
        .replaceAll('{{client_address}}', quote.clientAddress)
        .replaceAll(
          '{{subtotal}}',
          'R ${Helpers.formatCurrency(quote.subTotal)}',
        )
        .replaceAll('{{tax_amount}}', 'R ${Helpers.formatCurrency(quote.vat)}')
        .replaceAll(
          '{{total_amount}}',
          'R ${Helpers.formatCurrency(quote.total)}',
        );
  }

  // Get PDF color from template color value
  PdfColor _getPdfColor(int colorValue) {
    final color = Color(colorValue);
    return PdfColor(
      ((color.r * 255.0).round() & 0xff) / 255.0,
      ((color.g * 255.0).round() & 0xff) / 255.0,
      ((color.b * 255.0).round() & 0xff) / 255.0,
    );
  }

  // Get logo alignment from template logo position
  pw.MainAxisAlignment _getLogoAlignment(String? logoPosition) {
    switch (logoPosition?.toLowerCase()) {
      case 'center':
        return pw.MainAxisAlignment.center;
      case 'right':
        return pw.MainAxisAlignment.end;
      case 'left':
      default:
        return pw.MainAxisAlignment.spaceBetween;
    }
  }

  // Get the original quote document number from a document number string
  String _getOriginalQuoteNumberFromDoc(String docNumber) {
    try {
      final docNumberService = DocumentNumberService();
      final sequentialNumber = docNumberService.extractSequentialNumber(docNumber);
      final clientCode = docNumberService.extractClientCode(docNumber);
      final formattedNumber = sequentialNumber.toString().padLeft(4, '0');
      
      // Extract date from document number
      final dateStr = docNumberService.extractDate(docNumber);
      
      // Reconstruct quote number
      if (dateStr.isNotEmpty) {
        return 'QT#$formattedNumber-($dateStr)_$clientCode';
      }
      
      // Fallback: try to reconstruct from various prefixes
      return docNumber
          .replaceFirst(RegExp(r'INV#|IN#|DEP60#|DEP40#'), 'QT#');
    } catch (e) {
      // Fallback: reconstruct from document number
      return docNumber
          .replaceFirst(RegExp(r'INV#|IN#|DEP60#|DEP40#'), 'QT#');
    }
  }

  // Get the original quote document number for an invoice
  Future<String> _getOriginalQuoteNumber(QuoteModel invoice) async {
    try {
      // Extract sequential number and client code from invoice
      final docNumberService = DocumentNumberService();
      final sequentialNumber = docNumberService.extractSequentialNumber(
        invoice.docNumber,
      );
      final clientCode = docNumberService.extractClientCode(invoice.docNumber);

      // Look up the original quote with the same sequential number and client code
      // We need to find the quote that was used to create this invoice
      // The quote will have QT# prefix and the same sequential number and client code
      final quoteService = QuoteService();
      final allQuotes = await quoteService.getAllQuotes();

      // Find quotes with matching sequential number and client code
      final matchingQuotes = allQuotes.where((q) {
        if (q.documentType.toLowerCase() != 'quote') return false;
        final qSeqNum = docNumberService.extractSequentialNumber(q.docNumber);
        final qClientCode = docNumberService.extractClientCode(q.docNumber);
        return qSeqNum == sequentialNumber && qClientCode == clientCode;
      }).toList();

      // If we found matching quotes, return the one that was likely the original
      // (the one created before the invoice, or the oldest one)
      if (matchingQuotes.isNotEmpty) {
        // Sort by date (oldest first) to get the original quote
        matchingQuotes.sort((a, b) => a.date.compareTo(b.date));
        return matchingQuotes.first.docNumber;
      }

      // Fallback: reconstruct from invoice number (but this will have wrong timestamp)
      return _getOriginalQuoteNumberFromDoc(invoice.docNumber);
    } catch (e) {
      // Fallback: reconstruct from invoice number
      return _getOriginalQuoteNumberFromDoc(invoice.docNumber);
    }
  }

  // Generate PDF for quote/invoice
  Future<Uint8List> generateDocument(QuoteModel quote) async {
    // Load template if specified
    DocumentTemplateModel? template;
    if (quote.templateId != null) {
      try {
        template = await _templateService.getTemplateById(quote.templateId!);
      } catch (e) {
        // If template loading fails, continue with default template
        template = null;
      }
    }

    // Get the original quote number for invoices (before PDF generation)
    String? originalQuoteNumber;
    if (quote.documentType.toLowerCase() == 'invoice') {
      originalQuoteNumber = await _getOriginalQuoteNumber(quote);
    }

    final pdf = pw.Document();

    // Load images
    final logoImage = pw.MemoryImage(
      (await rootBundle.load(AppConstants.logoPath)).buffer.asUint8List(),
    );

    final logo2Image = pw.MemoryImage(
      (await rootBundle.load(AppConstants.logo2Path)).buffer.asUint8List(),
    );

    // Define styles (use template styling if available)
    final double baseFontSize =
        (template?.styling?['fontSize'] as num?)?.toDouble() ?? 10.0;
    final PdfColor primaryColor = template?.styling?['primaryColor'] != null
        ? _getPdfColor((template!.styling!['primaryColor'] as num).toInt())
        : PdfColors.orange800;
    final PdfColor secondaryColor = template?.styling?['secondaryColor'] != null
        ? _getPdfColor((template!.styling!['secondaryColor'] as num).toInt())
        : PdfColors.blue800;

    final normalStyle = pw.TextStyle(fontSize: baseFontSize);

    final boldStyle = pw.TextStyle(
      fontSize: baseFontSize,
      fontWeight: pw.FontWeight.bold,
    );

    // Add page to the PDF
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.symmetric(
          horizontal: 32,
          vertical: 24,
        ), // Reduce vertical margins to allow more content
        footer: (pw.Context context) {
          // Add a minimal footer with page number to ensure proper spacing
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: pw.EdgeInsets.only(top: 5),
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8),
            ),
          );
        },
        build: (pw.Context context) {
          return [
            // Custom header HTML if template has it
            if (template?.headerHtml != null &&
                template!.headerHtml!.isNotEmpty) ...[
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                margin: pw.EdgeInsets.only(bottom: 10),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF5F5F5),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(
                  _replaceVariables(template.headerHtml!, quote),
                  style: pw.TextStyle(
                    fontSize: baseFontSize,
                    color: primaryColor,
                  ),
                ),
              ),
            ],

            // Header with logo and document type
            pw.Row(
              mainAxisAlignment: _getLogoAlignment(template?.logoPosition),
              children: [
                if (template?.logoPosition != 'right') ...[
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [pw.Image(logoImage, width: 150)],
                  ),
                ],
                if (template?.logoPosition == 'center') pw.Spacer(),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: pw.BoxDecoration(
                        color: quote.documentType.toLowerCase() == 'invoice'
                            ? PdfColors.green700
                            : primaryColor,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        quote.documentType.toLowerCase() == 'deposit_invoice_60'
                            ? '60% DEPOSIT INVOICE'
                            : quote.documentType.toLowerCase() == 'deposit_invoice_40'
                                ? '40% REMAINING INVOICE'
                                : quote.documentType.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      quote.documentType.toLowerCase() == 'invoice'
                          ? 'Invoice No: ${quote.docNumber}'
                          : quote.documentType.toLowerCase() == 'deposit_invoice_60'
                              ? '60% Deposit Invoice No: ${quote.docNumber}'
                              : quote.documentType.toLowerCase() == 'deposit_invoice_40'
                                  ? '40% Remaining Invoice No: ${quote.docNumber}'
                                  : 'Quote No: ${quote.docNumber}',
                      style: pw.TextStyle(
                        fontSize: baseFontSize,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    // Show quote reference for invoices and deposit invoices
                    if (quote.documentType.toLowerCase() == 'invoice' ||
                        quote.documentType.toLowerCase() == 'deposit_invoice_60' ||
                        quote.documentType.toLowerCase() == 'deposit_invoice_40') ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Quote Ref: ${quote.originalQuoteDocNumber ?? originalQuoteNumber ?? _getOriginalQuoteNumberFromDoc(quote.docNumber)}',
                        style: pw.TextStyle(
                          fontSize: baseFontSize - 1,
                          color: secondaryColor,
                        ),
                      ),
                    ],
                    // Show 60% deposit invoice reference for 40% remaining invoices
                    if (quote.documentType.toLowerCase() == 'deposit_invoice_40' &&
                        quote.parentDepositInvoiceDocNumber != null &&
                        quote.parentDepositInvoiceDocNumber!.isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '60% Deposit Invoice Ref: ${quote.parentDepositInvoiceDocNumber}',
                        style: pw.TextStyle(
                          fontSize: baseFontSize - 1,
                          color: secondaryColor,
                        ),
                      ),
                    ],
                  ],
                ),
                if (template?.logoPosition == 'right') ...[
                  pw.Spacer(),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [pw.Image(logoImage, width: 150)],
                  ),
                ],
              ],
            ),

            // Company contact info (respect template showCompanyDetails)
            if (template?.showCompanyDetails ?? true) ...[
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                margin: pw.EdgeInsets.only(top: 10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(AppConstants.companyName, style: boldStyle),
                        pw.Text(
                          AppConstants.companyAddress,
                          style: normalStyle,
                        ),
                        pw.Text(
                          'Tel: ${AppConstants.companyPhone}',
                          style: normalStyle,
                        ),
                        pw.Text('VAT Reg No: 43629801', style: normalStyle),
                        pw.Text(
                          AppConstants.companyWebsite,
                          style: normalStyle,
                        ),
                      ],
                    ),
                    pw.Image(logo2Image, width: 100),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
            ],

            // Client and document info - Three column layout
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Invoice To / Quote To (Left column) - ALWAYS SHOWN (required for all documents)
                pw.Container(
                  width: 160,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        quote.documentType.toLowerCase() == 'invoice'
                            ? 'Billed To:'
                            : 'Quote To:',
                        style: boldStyle,
                      ),
                      pw.SizedBox(height: 8),
                      // Company Name (always shown)
                      pw.Text(quote.clientName, style: boldStyle),
                      pw.SizedBox(height: 5),
                      // Location (always shown)
                      pw.Text(
                        quote.clientLocation.isNotEmpty
                            ? quote.clientLocation
                            : quote.clientAddress,
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // VAT No (always shown, use "N/A" if empty)
                      pw.Text(
                        'VAT No: ${quote.clientVatNumber.isNotEmpty ? quote.clientVatNumber : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Contact Person (always shown, use "N/A" if empty)
                      pw.Text(
                        'Contact Person: ${quote.clientContactFirstName.isNotEmpty || quote.clientContactLastName.isNotEmpty ? "${quote.clientContactFirstName}${quote.clientContactLastName.isNotEmpty ? ' ${quote.clientContactLastName}' : ''}".trim() : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Mobile No (always shown, use "N/A" if empty)
                      pw.Text(
                        'Mobile No: ${quote.clientContactPhone.isNotEmpty ? quote.clientContactPhone : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Email Address (always shown, use "N/A" if empty)
                      pw.Text(
                        'Email Address: ${quote.clientContactEmail.isNotEmpty ? quote.clientContactEmail : "N/A"}',
                        style: normalStyle,
                      ),
                    ],
                  ),
                ),

                // Document details (Middle column)
                pw.Container(
                  width: 140,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Date:', style: boldStyle),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        Helpers.formatDate(quote.date),
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 8),
                      // For invoices, show "Invoice No" and "Quote Ref"
                      // For quotes, show "Quote No"
                      if (quote.documentType.toLowerCase() == 'invoice') ...[
                        pw.Text('Invoice No:', style: boldStyle),
                        pw.SizedBox(height: 2),
                        // Display invoice number with INV# prefix
                        pw.Text(quote.docNumber, style: normalStyle),
                        pw.SizedBox(height: 8),
                        pw.Text('Quote Ref:', style: boldStyle),
                        pw.SizedBox(height: 2),
                        // Use the original quote number (with original date and timestamp)
                        pw.Text(
                          originalQuoteNumber ??
                              quote.docNumber.replaceFirst(
                                RegExp(r'INV#|IN#'),
                                'QT#',
                              ),
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.blue800,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 8),
                      ] else ...[
                        pw.Text('Quote No:', style: boldStyle),
                        pw.SizedBox(height: 2),
                        pw.Text(quote.docNumber, style: normalStyle),
                        pw.SizedBox(height: 8),
                      ],
                      pw.Text('Cust Code:', style: boldStyle),
                      pw.SizedBox(height: 2),
                      pw.Text(quote.custCode, style: normalStyle),
                    ],
                  ),
                ),

                // Delivery address (Right column)
                pw.Container(
                  width: 160,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Delivery address:', style: boldStyle),
                      pw.SizedBox(height: 8),
                      // Company Name (always shown - no separate delivery name field)
                      pw.Text(quote.clientName, style: boldStyle),
                      pw.SizedBox(height: 5),
                      // Delivery Address - use custom address if different, otherwise use client address
                      pw.Text(
                        quote.sameDeliveryAsInvoice
                            ? (quote.clientLocation.isNotEmpty
                                ? quote.clientLocation
                                : quote.clientAddress)
                            : (quote.deliveryAddress.isNotEmpty
                                ? quote.deliveryAddress
                                : quote.clientAddress),
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // VAT No (always shown, use "N/A" if empty - no separate delivery VAT field)
                      pw.Text(
                        'VAT No: ${quote.clientVatNumber.isNotEmpty ? quote.clientVatNumber : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Contact Person - use delivery contact if different, otherwise use client contact
                      pw.Text(
                        quote.sameDeliveryAsInvoice
                            ? 'Contact Person: ${quote.clientContactFirstName.isNotEmpty || quote.clientContactLastName.isNotEmpty ? "${quote.clientContactFirstName}${quote.clientContactLastName.isNotEmpty ? ' ${quote.clientContactLastName}' : ''}".trim() : "N/A"}'
                            : 'Contact Person: ${quote.deliveryContactPerson.isNotEmpty ? quote.deliveryContactPerson : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Mobile No - use delivery contact phone if different, otherwise use client contact phone
                      pw.Text(
                        quote.sameDeliveryAsInvoice
                            ? 'Mobile No: ${quote.clientContactPhone.isNotEmpty ? quote.clientContactPhone : "N/A"}'
                            : 'Mobile No: ${quote.deliveryContactPhone.isNotEmpty ? quote.deliveryContactPhone : "N/A"}',
                        style: normalStyle,
                      ),
                      pw.SizedBox(height: 5),
                      // Email Address - use delivery contact email if different, otherwise use client contact email
                      pw.Text(
                        quote.sameDeliveryAsInvoice
                            ? 'Email Address: ${quote.clientContactEmail.isNotEmpty ? quote.clientContactEmail : "N/A"}'
                            : 'Email Address: ${quote.deliveryContactEmail.isNotEmpty ? quote.deliveryContactEmail : "N/A"}',
                        style: normalStyle,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // Items table
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Table(
                border: pw.TableBorder.all(),
                columnWidths: {
                  0: pw.FlexColumnWidth(2),
                  1: pw.FlexColumnWidth(5),
                  2: pw.FlexColumnWidth(1),
                  3: pw.FlexColumnWidth(2),
                  4: pw.FlexColumnWidth(2),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: PdfColors.grey300),
                    children: [
                      pw.Padding(
                        padding: pw.EdgeInsets.all(5),
                        child: pw.Text('ItemCode', style: boldStyle),
                      ),
                      pw.Padding(
                        padding: pw.EdgeInsets.all(5),
                        child: pw.Text('Description', style: boldStyle),
                      ),
                      pw.Padding(
                        padding: pw.EdgeInsets.all(5),
                        child: pw.Text('Qty', style: boldStyle),
                      ),
                      pw.Padding(
                        padding: pw.EdgeInsets.all(5),
                        child: pw.Text('Unit Price', style: boldStyle),
                      ),
                      pw.Padding(
                        padding: pw.EdgeInsets.all(5),
                        child: pw.Text('Total', style: boldStyle),
                      ),
                    ],
                  ),
                  ...quote.items.map(
                    (item) => pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(item.itemCode, style: normalStyle),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(item.description, style: normalStyle),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(
                            item.quantity.toString(),
                            style: normalStyle,
                          ),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(
                            Helpers.formatCurrency(item.unitPriceWithMargin),
                            style: normalStyle,
                          ),
                        ),
                        pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(
                            Helpers.formatCurrency(item.total),
                            style: normalStyle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 20),

            // Remarks and totals
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Remarks box - Always show (empty or filled)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 300,
                      constraints: pw.BoxConstraints(
                        minHeight: 80,
                        maxHeight: 200, // Allow expansion for longer remarks
                      ),
                      padding: pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(),
                        borderRadius: pw.BorderRadius.circular(10),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Text('Remarks:', style: boldStyle),
                          pw.SizedBox(height: 5),
                          // Ensure remarks are always displayed, handling empty strings and multi-line text
                          pw.Text(
                            quote.remarks.trim().isNotEmpty
                                ? quote.remarks.trim()
                                : '',
                            style: normalStyle,
                            maxLines: null, // Allow unlimited lines
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Totals
                pw.Container(
                  width: 200,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(),
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text('Sub Total', style: normalStyle),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text(
                              Helpers.formatCurrency(quote.subTotal),
                              style: normalStyle,
                            ),
                          ),
                        ],
                      ),
                      pw.Divider(),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text('Discount', style: normalStyle),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text(
                              Helpers.formatCurrency(quote.discount),
                              style: normalStyle,
                            ),
                          ),
                        ],
                      ),
                      pw.Divider(),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text('VAT', style: normalStyle),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text(
                              Helpers.formatCurrency(quote.vat),
                              style: normalStyle,
                            ),
                          ),
                        ],
                      ),
                      pw.Divider(),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text('Total', style: boldStyle),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.all(5),
                            child: pw.Text(
                              Helpers.formatCurrency(quote.total),
                              style: boldStyle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // Banking Details section - For invoices and deposit invoices
            if (quote.documentType.toLowerCase() == 'invoice' ||
                quote.documentType.toLowerCase() == 'deposit_invoice_60' ||
                quote.documentType.toLowerCase() == 'deposit_invoice_40') ...[
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Banking Details', style: boldStyle),
                    pw.SizedBox(height: 8),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'Bank Name: ', style: boldStyle),
                          pw.TextSpan(
                            text: 'Standard Bank',
                            style: normalStyle,
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(
                            text: 'Legal entity name: ',
                            style: boldStyle,
                          ),
                          pw.TextSpan(
                            text: 'Canyon Protection Services (Pty) Ltd',
                            style: normalStyle,
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(
                            text: 'Account Number: ',
                            style: boldStyle,
                          ),
                          pw.TextSpan(text: '221003304', style: normalStyle),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'Account Type: ', style: boldStyle),
                          pw.TextSpan(
                            text: 'Business Account',
                            style: normalStyle,
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'Branch Code: ', style: boldStyle),
                          pw.TextSpan(text: '018105', style: normalStyle),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(
                            text: 'Reference for payment: ',
                            style: boldStyle,
                          ),
                          pw.TextSpan(
                            text: quote.docNumber,
                            style: normalStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 15),
            ],

            // Terms and Conditions section - Separate from Remarks
            if (quote.documentType.toLowerCase() == 'quote') ...[
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      template?.termsAndConditions != null &&
                              template!.termsAndConditions!.isNotEmpty
                          ? _replaceVariables(
                              template.termsAndConditions!,
                              quote,
                            )
                          : quote.termsAndConditions.isNotEmpty
                          ? quote.termsAndConditions
                          : 'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply.',
                      style: pw.TextStyle(
                        fontSize: baseFontSize - 1,
                        fontStyle: pw.FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 15),
            ],

            // Surveyor and Preparer Information - Only show for quotes, not invoices
            if (quote.documentType.toLowerCase() == 'quote') ...[
              pw.SizedBox(height: 10), // Add extra space before the section
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Site Survey Completed By Information (if included)
                  if (quote.includeSurveySection &&
                      quote.surveyCompletedByName.isNotEmpty)
                    pw.Container(
                      width: 220,
                      padding: pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(),
                        borderRadius: pw.BorderRadius.circular(10),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Site Survey Completed By:',
                            style: boldStyle,
                          ),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            quote.surveyCompletedByName,
                            style: normalStyle,
                          ),
                          if (quote.surveyCompletedByEmail.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Email: ${quote.surveyCompletedByEmail}',
                              style: normalStyle,
                            ),
                          ],
                          if (quote.includeSurveyPhone &&
                              quote.surveyCompletedByPhone.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Tel: ${quote.surveyCompletedByPhone}',
                              style: normalStyle,
                            ),
                          ],
                        ],
                      ),
                    ),

                  // Preparer Information
                  if (quote.preparerName.isNotEmpty)
                    pw.Container(
                      width: 220,
                      padding: pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(),
                        borderRadius: pw.BorderRadius.circular(10),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Quote Prepared By:', style: boldStyle),
                          pw.SizedBox(height: 5),
                          pw.Text(quote.preparerName, style: normalStyle),
                          if (quote.preparerEmail.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Email: ${quote.preparerEmail}',
                              style: normalStyle,
                            ),
                          ],
                          if (quote.includePreparerPhone &&
                              quote.preparerPhone.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Tel: ${quote.preparerPhone}',
                              style: normalStyle,
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ],

            // Custom notes section from template
            if (template?.notesSection != null &&
                template!.notesSection!.isNotEmpty) ...[
              pw.SizedBox(height: 15),
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(),
                  borderRadius: pw.BorderRadius.circular(10),
                  color: PdfColor.fromInt(0xFFFFF9E6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Notes:', style: boldStyle),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      _replaceVariables(template.notesSection!, quote),
                      style: normalStyle,
                    ),
                  ],
                ),
              ),
            ],

            // Custom footer HTML from template
            if (template?.footerHtml != null &&
                template!.footerHtml!.isNotEmpty) ...[
              pw.SizedBox(height: 15),
              pw.Container(
                padding: pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF5F5F5),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(
                  _replaceVariables(template.footerHtml!, quote),
                  style: pw.TextStyle(
                    fontSize: baseFontSize,
                    color: secondaryColor,
                  ),
                ),
              ),
            ],

            // Payment Terms & Conditions section - Positioned at bottom left
            // For quotes and deposit invoices
            if (quote.documentType.toLowerCase() == 'quote' ||
                quote.documentType.toLowerCase() == 'deposit_invoice_60' ||
                quote.documentType.toLowerCase() == 'deposit_invoice_40') ...[
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.bottomLeft,
                child: pw.Container(
                  width: 400, // Constrain width to fit on one page
                  padding: pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 0.5),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        'Payment Terms & Conditions',
                        style: pw.TextStyle(
                          fontSize: baseFontSize - 3,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'By accepting this quotation, you acknowledge and agree to the following terms:',
                        style: pw.TextStyle(fontSize: baseFontSize - 4),
                      ),
                      pw.SizedBox(height: 4),
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '1. Deposit Requirement: ',
                              style: pw.TextStyle(
                                fontSize: baseFontSize - 4,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.TextSpan(
                              text:
                                  'A 60% deposit of the total quoted amount is required before any work will commence. An invoice for this deposit will be issued upon acceptance of the quotation.',
                              style: pw.TextStyle(fontSize: baseFontSize - 4),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '2. Final Payment: ',
                              style: pw.TextStyle(
                                fontSize: baseFontSize - 4,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.TextSpan(
                              text:
                                  'The remaining 40% balance becomes payable within 5 working days from the date the final invoice is issued upon completion of all work.',
                              style: pw.TextStyle(fontSize: baseFontSize - 4),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '3. Non-Payment Clause: ',
                              style: pw.TextStyle(
                                fontSize: baseFontSize - 4,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.TextSpan(
                              text:
                                  'Should the final payment not be made within the required timeframe, CPS reserves the right to remove any and all installed equipment. In such a case, you will be liable for labour charges (at the hourly rate specified in the initial quotation) for the re-installation of any removed equipment.',
                              style: pw.TextStyle(fontSize: baseFontSize - 4),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '4. Ownership of Equipment: ',
                              style: pw.TextStyle(
                                fontSize: baseFontSize - 4,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.TextSpan(
                              text:
                                  'CPS retains full ownership of all supplied and installed equipment until 100% of the quoted amount has been paid in full. Once full payment is received, CPS will issue a delivery note as well as a \'Paid\' invoice for all items and services included in the accepted quotation.',
                              style: pw.TextStyle(fontSize: baseFontSize - 4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Add a small space at the bottom to ensure content isn't cut off
            pw.SizedBox(height: 5),
          ];
        },
      ),
    );

    return pdf.save();
  }

  // Print document with preview
  Future<void> printDocument(QuoteModel quote, BuildContext context) async {
    // Navigate to preview screen
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => PdfPreviewScreen(quote: quote, pdfService: this),
      ),
    );
  }

  // Save document
  Future<void> saveDocument(QuoteModel quote) async {
    final pdfData = await generateDocument(quote);
    final fileName =
        '${quote.documentType.replaceAll(' ', '_')}_${quote.docNumber}.pdf';
    
    // Save to local storage for offline access
    try {
      await _savePdfToLocalStorage(pdfData, fileName);
    } catch (e) {
      // Log error but continue with share
      _logger.w('Failed to save PDF to local storage: $e');
    }
    
    // Share/print the PDF
    await Printing.sharePdf(bytes: pdfData, filename: fileName);
  }

  // Save PDF to local storage for offline access
  Future<void> _savePdfToLocalStorage(Uint8List pdfData, String fileName) async {
    if (kIsWeb) {
      // On web, PDFs are handled via browser download/share, not local file storage
      _logger.i('PDF save to local storage skipped on web platform');
      return;
    }
    
    try {
      final directory = await getApplicationDocumentsDirectory();
      final pdfsDir = Directory('${directory.path}/pdfs');
      if (!await pdfsDir.exists()) {
        await pdfsDir.create(recursive: true);
      }
      
      final file = File('${pdfsDir.path}/$fileName');
      await file.writeAsBytes(pdfData);
      _logger.i('PDF saved to local storage: ${file.path}');
    } catch (e) {
      _logger.e('Error saving PDF to local storage: $e');
      rethrow;
    }
  }

  // Get saved PDF from local storage
  Future<File?> getSavedPdf(String fileName) async {
    if (kIsWeb) {
      // On web, local file storage is not available
      _logger.w('Getting saved PDF from local storage is not supported on web');
      return null;
    }
    
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/pdfs/$fileName');
      if (await file.exists()) {
        return file;
      }
      return null;
    } catch (e) {
      _logger.e('Error getting saved PDF: $e');
      return null;
    }
  }

  // List all saved PDFs
  Future<List<File>> listSavedPdfs() async {
    if (kIsWeb) {
      // On web, local file storage is not available
      _logger.w('Listing saved PDFs from local storage is not supported on web');
      return [];
    }
    
    try {
      final directory = await getApplicationDocumentsDirectory();
      final pdfsDir = Directory('${directory.path}/pdfs');
      if (!await pdfsDir.exists()) {
        return [];
      }
      
      final files = pdfsDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.pdf'))
          .toList();
      
      // Sort by modification date (newest first)
      files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      
      return files;
    } catch (e) {
      _logger.e('Error listing saved PDFs: $e');
      return [];
    }
  }
}
