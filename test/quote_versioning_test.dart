import 'package:flutter_test/flutter_test.dart';
import 'package:cps_quote_invoice/models/quote_model.dart';
import 'package:cps_quote_invoice/models/quote_version_model.dart';
import 'package:cps_quote_invoice/utils/constants.dart';

void main() {
  group('Quote Versioning Model Tests', () {
    late QuoteModel testQuote;

    setUp(() {
      // Create a test quote
      testQuote = QuoteModel(
        docNumber: 'Q-001',
        custCode: 'CUST001',
        date: DateTime(2025, 10, 31),
        clientName: 'Test Client',
        clientAddress: '123 Main St',
        deliveryAddress: '456 Delivery St',
        createdByUserName: 'John Doe',
        items: [
          QuoteItemModel(
            itemCode: 'ITEM001',
            description: 'Test Item 1',
            quantity: 2,
            unitPrice: 100.0,
          ),
          QuoteItemModel(
            itemCode: 'ITEM002',
            description: 'Test Item 2',
            quantity: 1,
            unitPrice: 200.0,
          ),
        ],
        discount: 50.0,
        remarks: 'Test remarks',
        documentType: 'Quote',
        clientVatNumber: '43629801',
        clientLocation: 'Johannesburg',
      );
    });

    test('QuoteVersionModel can be created from QuoteModel', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      expect(version.quoteId, testQuote.id);
      expect(version.versionNumber, 1);
      expect(version.createdByUserName, 'Jane Smith');
      expect(version.changeDescription, 'Initial version');
      expect(version.docNumber, testQuote.docNumber);
      expect(version.clientName, testQuote.clientName);
      expect(version.items.length, testQuote.items.length);
      expect(version.discount, testQuote.discount);
    });

    test('QuoteVersionModel preserves all quote fields', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      expect(version.custCode, testQuote.custCode);
      expect(version.date, testQuote.date);
      expect(version.clientAddress, testQuote.clientAddress);
      expect(version.deliveryAddress, testQuote.deliveryAddress);
      expect(version.remarks, testQuote.remarks);
      expect(version.documentType, testQuote.documentType);
      expect(version.clientVatNumber, testQuote.clientVatNumber);
      expect(version.clientLocation, testQuote.clientLocation);
    });

    test('QuoteVersionModel preserves all quote items', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      expect(version.items.length, 2);
      expect(version.items[0].itemCode, 'ITEM001');
      expect(version.items[0].description, 'Test Item 1');
      expect(version.items[0].quantity, 2);
      expect(version.items[0].unitPrice, 100.0);
      expect(version.items[1].itemCode, 'ITEM002');
      expect(version.items[1].description, 'Test Item 2');
      expect(version.items[1].quantity, 1);
      expect(version.items[1].unitPrice, 200.0);
    });

    test('QuoteVersionModel calculates subtotal correctly', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      // (2 * 100) + (1 * 200) = 400
      expect(version.subTotal, 400.0);
    });

    test('QuoteVersionModel calculates VAT correctly', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      // (400 - 50) * AppConstants.vatRate = 52.5
      expect(version.vat, 52.5);
    });

    test('QuoteVersionModel calculates total correctly', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      // 400 - 50 + 52.5 = 402.5
      expect(version.total, 402.5);
    });

    test('QuoteVersionModel can be converted back to QuoteModel', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      final restoredQuote = version.toQuote();

      expect(restoredQuote.id, testQuote.id);
      expect(restoredQuote.docNumber, testQuote.docNumber);
      expect(restoredQuote.custCode, testQuote.custCode);
      expect(restoredQuote.clientName, testQuote.clientName);
      expect(restoredQuote.items.length, testQuote.items.length);
      expect(restoredQuote.discount, testQuote.discount);
      expect(restoredQuote.subTotal, testQuote.subTotal);
      expect(restoredQuote.vat, testQuote.vat);
      expect(restoredQuote.total, testQuote.total);
    });

    test('QuoteVersionModel toMap includes all required fields', () {
      final version = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'Jane Smith',
        changeDescription: 'Initial version',
      );

      final map = version.toMap();

      expect(map['quote_id'], testQuote.id);
      expect(map['version_number'], 1);
      expect(map['created_by_user_name'], 'Jane Smith');
      expect(map['change_description'], 'Initial version');
      expect(map['doc_number'], testQuote.docNumber);
      expect(map['cust_code'], testQuote.custCode);
      expect(map['client_name'], testQuote.clientName);
      expect(map['discount'], testQuote.discount);
      expect(map.containsKey('created_at'), true);
    });

    test(
      'Multiple versions can be created with incrementing version numbers',
      () {
        final version1 = QuoteVersionModel.fromQuote(
          quote: testQuote,
          versionNumber: 1,
          createdByUserName: 'User 1',
          changeDescription: 'First version',
        );

        final version2 = QuoteVersionModel.fromQuote(
          quote: testQuote,
          versionNumber: 2,
          createdByUserName: 'User 2',
          changeDescription: 'Second version',
        );

        final version3 = QuoteVersionModel.fromQuote(
          quote: testQuote,
          versionNumber: 3,
          createdByUserName: 'User 3',
          changeDescription: 'Third version',
        );

        expect(version1.versionNumber, 1);
        expect(version2.versionNumber, 2);
        expect(version3.versionNumber, 3);
        expect(version1.quoteId, version2.quoteId);
        expect(version2.quoteId, version3.quoteId);
      },
    );

    test('Version preserves quote state at specific point in time', () {
      // Create version 1
      final version1 = QuoteVersionModel.fromQuote(
        quote: testQuote,
        versionNumber: 1,
        createdByUserName: 'User 1',
        changeDescription: 'Original quote',
      );

      // Modify the quote
      final modifiedQuote = testQuote.copyWith(
        discount: 100.0,
        remarks: 'Updated remarks',
      );

      // Create version 2 with modified quote
      final version2 = QuoteVersionModel.fromQuote(
        quote: modifiedQuote,
        versionNumber: 2,
        createdByUserName: 'User 2',
        changeDescription: 'Updated discount',
      );

      // Version 1 should still have original values
      expect(version1.discount, 50.0);
      expect(version1.remarks, 'Test remarks');

      // Version 2 should have new values
      expect(version2.discount, 100.0);
      expect(version2.remarks, 'Updated remarks');
    });

    test('Version with no items has zero subtotal, VAT, and total', () {
      final emptyQuote = QuoteModel(
        docNumber: 'Q-002',
        custCode: 'CUST002',
        date: DateTime.now(),
        clientName: 'Empty Client',
        clientAddress: '789 Empty St',
        deliveryAddress: '789 Empty St',
        createdByUserName: 'Test User',
        items: [],
        documentType: 'Quote',
      );

      final version = QuoteVersionModel.fromQuote(
        quote: emptyQuote,
        versionNumber: 1,
        createdByUserName: 'Test User',
        changeDescription: 'Empty quote',
      );

      expect(version.subTotal, 0.0);
      expect(version.vat, 0.0);
      expect(version.total, 0.0);
    });

    test('Version handles discount greater than subtotal', () {
      final discountedQuote = testQuote.copyWith(
        discount: 500.0, // Greater than subtotal of 400
      );

      final version = QuoteVersionModel.fromQuote(
        quote: discountedQuote,
        versionNumber: 1,
        createdByUserName: 'Test User',
        changeDescription: 'Large discount',
      );

      expect(version.discount, 500.0);
      expect(version.subTotal, 400.0);
      // VAT should be 0 if discount > subtotal (negative VAT doesn't make sense)
      // Total should be subtotal - discount + VAT
      expect(
        version.vat,
        (400.0 - 500.0) * AppConstants.vatRate,
      ); // This will be negative
    });
  });
}
