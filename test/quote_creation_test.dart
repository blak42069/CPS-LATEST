import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:cps_quote_invoice/models/quote_model.dart';
import 'package:cps_quote_invoice/models/client_model.dart';

void main() {
  group('Quote Creation Tests', () {
    test('Quote model includes delivery address options', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        sameDeliveryAsInvoice: false,
        deliveryContactPerson: 'John Doe',
        deliveryContactPhone: '0123456789',
      );

      expect(quote.sameDeliveryAsInvoice, false);
      expect(quote.deliveryContactPerson, 'John Doe');
      expect(quote.deliveryContactPhone, '0123456789');
    });

    test('Quote model includes survey completed by options', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        surveyCompletedByMe: false,
        surveyCompletedByName: 'Jane Smith',
        surveyCompletedByEmail: 'jane@example.com',
        surveyCompletedByPhone: '0987654321',
      );

      expect(quote.surveyCompletedByMe, false);
      expect(quote.surveyCompletedByName, 'Jane Smith');
      expect(quote.surveyCompletedByEmail, 'jane@example.com');
      expect(quote.surveyCompletedByPhone, '0987654321');
    });

    test('Quote model includes client VAT number', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        clientVatNumber: '43629801',
      );

      expect(quote.clientVatNumber, '43629801');
    });

    test('Quote model includes contact phone', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        clientContactPhone: '0123456789',
      );

      expect(quote.clientContactPhone, '0123456789');
    });

    test('Quote model includes preparer phone', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        preparerPhone: '0123456789',
        includePreparerPhone: true,
      );

      expect(quote.preparerPhone, '0123456789');
      expect(quote.includePreparerPhone, true);
    });

    test('Quote model includes survey phone option', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        includeSurveyPhone: true,
      );

      expect(quote.includeSurveyPhone, true);
    });

    test('Quote model includes survey section option', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        includeSurveySection: true,
      );

      expect(quote.includeSurveySection, true);
    });

    test('Quote model includes terms and conditions', () {
      final customTerms = 'Custom T&C text';
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        termsAndConditions: customTerms,
      );

      expect(quote.termsAndConditions, customTerms);
    });

    test('Client model includes VAT number', () {
      final client = ClientModel(
        id: const Uuid().v4(),
        name: 'Test Client',
        address: '123 Main St',
        vatNumber: '43629801',
      );

      expect(client.vatNumber, '43629801');
    });

    test('Client model includes contact phone', () {
      final client = ClientModel(
        id: const Uuid().v4(),
        name: 'Test Client',
        address: '123 Main St',
        contactPhone: '0123456789',
      );

      expect(client.contactPhone, '0123456789');
    });

    test('Quote copyWith preserves delivery address options', () {
      final quote = QuoteModel(
        docNumber: '1',
        custCode: 'CUST0001',
        date: DateTime.now(),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
        sameDeliveryAsInvoice: false,
        deliveryContactPerson: 'John Doe',
      );

      final copiedQuote = quote.copyWith(clientName: 'Updated Client');

      expect(copiedQuote.sameDeliveryAsInvoice, false);
      expect(copiedQuote.deliveryContactPerson, 'John Doe');
      expect(copiedQuote.clientName, 'Updated Client');
    });
  });
}
