import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:file_selector/file_selector.dart';

import '../models/item_model.dart';
import '../models/category_model.dart';
import '../models/client_model.dart';
import '../models/quote_model.dart';
import '../utils/logger.dart';
import '../utils/db_setup.dart';

class ExcelService {
  static final Logger _logger = Logger('ExcelService');

  // Colors for identifying category and subcategory rows
  // Yellow background for categories (common yellow shades in Excel)
  // Category color: Yellow #FFEB3B (with alpha: FFFFEB3B)
  static const List<int> categoryColorHexes = [
    0xFFFFEB3B, // Exact yellow from template - PRIORITY
    0xFFFFFF00, // Pure yellow (fallback)
    0xFFFFF9C4, // Very light yellow (fallback)
    0xFFFFF59D, // Light yellow (fallback)
  ];

  // Subcategory color: Green #C8E6C9 (with alpha: FFC8E6C9)
  static const List<int> subcategoryColorHexes = [
    0xFFC8E6C9, // Exact green from template - PRIORITY
    0xFF4CAF50, // Material green (fallback)
    0xFF8BC34A, // Light green (fallback)
    0xFF81C784, // Medium green (fallback)
  ];

  // Column indices for import template
  static const int supplierCodeCol = 0;
  static const int supplierNameCol = 1;
  static const int descriptionCol = 2;
  static const int modelNumberCol = 3;
  static const int unitPriceCol = 4;
  static const int imageUrlCol = 5; // Optional

  /// Ensure database tables are created
  static Future<void> ensureDatabaseSetup() async {
    try {
      // Initialize database and create required tables
      await DbSetup.initialize();
      _logger.i('Database setup completed');
    } catch (e) {
      _logger.e('Error setting up database: $e');
    }
  }

  /// Pick an Excel file from the file system
  static Future<XFile?> pickExcelFile() async {
    try {
      // Ensure database is set up before picking file
      await ensureDatabaseSetup();

      final XTypeGroup typeGroup = XTypeGroup(
        label: 'Excel Files',
        extensions: ['xlsx', 'xls'],
      );

      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      return file;
    } catch (e) {
      _logger.e('Error picking Excel file: $e');
      return null;
    }
  }

  /// Process the Excel file and extract categories, subcategories, and items
  static Future<Map<String, dynamic>> processExcelFile(XFile file) async {
    try {
      List<CategoryModel> categories = [];
      List<ItemModel> items = [];

      // Read the Excel file
      late Excel excel;
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        excel = Excel.decodeBytes(bytes);
      } else {
        final bytes = await File(file.path).readAsBytes();
        excel = Excel.decodeBytes(bytes);
      }

      // Look for the "Products" sheet specifically
      // If not found, fall back to the first sheet
      String? sheetName;
      if (excel.tables.containsKey('Products')) {
        sheetName = 'Products';
      } else if (excel.tables.isNotEmpty) {
        sheetName = excel.tables.keys.first;
        _logger.w('"Products" sheet not found, using first sheet: $sheetName');
      } else {
        throw Exception('No sheets found in Excel file');
      }

      final table = excel.tables[sheetName];

      if (table == null) {
        throw Exception('No data found in Excel file');
      }

      CategoryModel? currentCategory;
      SubcategoryModel? currentSubcategory;

      _logger.i('Processing Excel file: ${table.maxRows} total rows found');

      // Process rows
      for (int rowIndex = 0; rowIndex < table.maxRows; rowIndex++) {
        final row = table.rows[rowIndex];

        if (row.isEmpty) {
          _logger.d('Row $rowIndex: Empty row, skipping');
          continue;
        }

        // Check if this is the header row
        if (rowIndex == 0) {
          final headerValues = <String>[];
          for (int col = 0; col < row.length && col < 6; col++) {
            headerValues.add(_getCellValue(row[col]));
          }
          _logger.i('Row 0 (Header): ${headerValues.join(", ")}');
          continue; // Skip header row
        }

        // Check if the first cell in the row has a value
        final cellValue = _getCellValue(row[0]);

        // Get all cell values for debugging
        final rowValues = <String>[];
        for (int col = 0; col < row.length && col < 6; col++) {
          rowValues.add(_getCellValue(row[col]));
        }
        _logger.d('Row $rowIndex: [${rowValues.join(" | ")}]');

        // Try to detect row type by cell background color first
        bool isCategoryRowByColor = false;
        bool isSubcategoryRowByColor = false;

        // Check the first cell's background color
        if (row[0] != null) {
          final firstCellColor = _getCellBackgroundColor(table, rowIndex, 0);
          if (firstCellColor != null) {
            _logger.d(
              'Row $rowIndex: Cell background color detected: ${firstCellColor.toRadixString(16).toUpperCase()}',
            );
            isCategoryRowByColor = categoryColorHexes.contains(firstCellColor);
            isSubcategoryRowByColor = subcategoryColorHexes.contains(
              firstCellColor,
            );
            if (isCategoryRowByColor) {
              _logger.d('Row $rowIndex: Category detected by color');
            }
            if (isSubcategoryRowByColor) {
              _logger.d('Row $rowIndex: Subcategory detected by color');
            }
          }
        }

        // Fallback: Check if this row looks like a category (first cell has value, others are empty)
        // A category row: first cell has value, and all other cells (columns 1-5) are empty
        bool isCategoryRowByStructure = false;
        if (cellValue.isNotEmpty && !cellValue.startsWith('  ')) {
          // Check if all other cells (columns 1-5) are empty
          bool allOtherCellsEmpty = true;
          // Check up to column 5 (the last expected column)
          for (int col = 1; col < row.length && col <= 5; col++) {
            final otherCellValue = _getCellValue(row[col]);
            if (otherCellValue.isNotEmpty) {
              allOtherCellsEmpty = false;
              break;
            }
          }
          // If row has more than 5 columns, check if they're all empty too
          if (allOtherCellsEmpty && row.length > 5) {
            for (int col = 6; col < row.length; col++) {
              final otherCellValue = _getCellValue(row[col]);
              if (otherCellValue.isNotEmpty) {
                allOtherCellsEmpty = false;
                break;
              }
            }
          }
          if (allOtherCellsEmpty) {
            isCategoryRowByStructure = true;
          }
        }

        // Fallback: Check if this row looks like a subcategory (indented with 2 spaces)
        bool isSubcategoryRowByStructure =
            cellValue.isNotEmpty &&
            cellValue.startsWith('  ') &&
            currentCategory != null;

        // Determine row type: prioritize color detection, fallback to structure
        bool isCategoryRow =
            isCategoryRowByColor ||
            (isCategoryRowByStructure &&
                !isSubcategoryRowByColor &&
                !isSubcategoryRowByStructure);
        bool isSubcategoryRow =
            isSubcategoryRowByColor ||
            (isSubcategoryRowByStructure &&
                !isCategoryRowByColor &&
                !isCategoryRow);

        _logger.d(
          'Row $rowIndex: isCategory=$isCategoryRow, isSubcategory=$isSubcategoryRow, hasCategory=${currentCategory != null}',
        );

        // Validate category row: first cell has value, all other cells must be empty
        if (isCategoryRow) {
          // Double-check that all other cells are empty (check all columns)
          bool allOtherCellsEmpty = true;
          for (int col = 1; col < row.length; col++) {
            final otherCellValue = _getCellValue(row[col]);
            if (otherCellValue.isNotEmpty) {
              allOtherCellsEmpty = false;
              break;
            }
          }

          if (allOtherCellsEmpty && cellValue.isNotEmpty) {
            // This is a category row
            final categoryName = cellValue.trim();
            if (categoryName.isNotEmpty) {
              _logger.i('Row $rowIndex: Found category "$categoryName"');
              currentCategory = CategoryModel(
                id: const Uuid().v4(),
                name: categoryName,
              );
              categories.add(currentCategory);
              currentSubcategory = null;
              continue; // Skip to next row
            } else {
              _logger.w(
                'Row $rowIndex: Category row detected but name is empty',
              );
            }
          } else {
            _logger.d(
              'Row $rowIndex: Category row candidate but validation failed (allOtherCellsEmpty=$allOtherCellsEmpty, cellValue="$cellValue", rowLength=${row.length})',
            );
            // Log first few other cell values for debugging
            if (row.length > 1) {
              final otherValues = <String>[];
              for (int col = 1; col < row.length && col <= 5; col++) {
                otherValues.add('col$col="${_getCellValue(row[col])}"');
              }
              _logger.d(
                'Row $rowIndex: Other cell values: ${otherValues.join(", ")}',
              );
            }
          }
        }

        // Validate subcategory row: first cell indented with 2 spaces, all other cells empty
        if (isSubcategoryRow && currentCategory != null) {
          bool allOtherCellsEmpty = true;
          for (int col = 1; col < row.length; col++) {
            if (_getCellValue(row[col]).isNotEmpty) {
              allOtherCellsEmpty = false;
              break;
            }
          }

          if (allOtherCellsEmpty && cellValue.startsWith('  ')) {
            // This is a subcategory row
            final subcategoryName = cellValue.trim();
            if (subcategoryName.isNotEmpty) {
              _logger.i(
                'Row $rowIndex: Found subcategory "$subcategoryName" under category "${currentCategory.name}"',
              );
              currentSubcategory = SubcategoryModel(
                id: const Uuid().v4(),
                name: subcategoryName,
                categoryId: currentCategory.id,
              );
              currentCategory.subcategories.add(currentSubcategory);
              continue; // Skip to next row
            }
          }
        }
        // This is an item row (not a category or subcategory)
        if (currentCategory != null && !isCategoryRow && !isSubcategoryRow) {
          // Check if row has enough columns (at least 5 for required fields)
          if (row.length < 5) {
            _logger.d(
              'Row $rowIndex: Skipping - not enough columns (${row.length} < 5)',
            );
            continue;
          }

          final supplierCode = _getCellValue(row[supplierCodeCol]);
          final supplierName = row.length > supplierNameCol
              ? _getCellValue(row[supplierNameCol])
              : '';
          final description = _getCellValue(row[descriptionCol]);
          final modelNumber = row.length > modelNumberCol
              ? _getCellValue(row[modelNumberCol])
              : '';
          final unitPriceStr = row.length > unitPriceCol
              ? _getCellValue(row[unitPriceCol])
              : '0';
          final imageUrl = row.length > imageUrlCol
              ? _getCellValue(row[imageUrlCol])
              : '';

          // Validate required fields
          if (supplierCode.isEmpty ||
              supplierName.isEmpty ||
              description.isEmpty) {
            _logger.d(
              'Row $rowIndex: Skipping - missing required fields (supplierCode="$supplierCode", supplierName="$supplierName", description="$description")',
            );
            continue; // Skip rows with missing required fields
          }

          // Use the improved price parsing method
          double price = _parsePriceValue(unitPriceStr);
          if (price <= 0) {
            _logger.d(
              'Row $rowIndex: Skipping - invalid price ($unitPriceStr -> $price)',
            );
            continue; // Skip rows with invalid price
          }

          _logger.d(
            'Row $rowIndex: Processing item - "$description" (Price: $price)',
          );

          // Determine if model number should be set
          final bool hasModelNumber = modelNumber.isNotEmpty;
          final String? finalModelNumber = hasModelNumber ? modelNumber : null;

          final item = ItemModel(
            id: const Uuid().v4(),
            supplierCode: supplierCode,
            supplierName: supplierName,
            description: description,
            unitPrice: price,
            addedByUserName: 'System', // Default user for imported items
            addedByUserPin: '', // No PIN for system-added items
            images: imageUrl.isNotEmpty ? [imageUrl] : null,
            categoryId: currentCategory.id,
            categoryName: currentCategory.name,
            subcategoryId: currentSubcategory?.id,
            subcategoryName: currentSubcategory?.name,
            modelNumber: finalModelNumber,
            noModelNumber: !hasModelNumber,
          );

          items.add(item);
        } else {
          if (currentCategory == null) {
            _logger.d('Row $rowIndex: Skipping - no current category');
          }
        }
      }

      _logger.i(
        'Import complete: ${categories.length} categories, ${items.length} items found',
      );

      return {'categories': categories, 'items': items};
    } catch (e) {
      _logger.e('Error processing Excel file: $e');
      rethrow;
    }
  }

  /// Helper method to get cell value as string
  static String _getCellValue(dynamic cell) {
    if (cell == null) return '';
    if (cell is String) return cell.trim();

    // Handle Excel Data objects more carefully
    if (cell is Data) {
      // For numeric values, try to get the raw value
      var value = cell.value;
      if (value != null) {
        final strValue = value.toString().trim();
        // Return empty string if the value is null, empty, or represents null
        if (strValue.isEmpty || strValue == 'null' || strValue == 'Null') {
          return '';
        }
        return strValue;
      }
      // If value is null, the cell is empty
      return '';
    }

    // For other types, convert to string but check for null/empty
    final str = cell.toString().trim();
    if (str.isEmpty || str == 'null' || str == 'Null') {
      return '';
    }
    return str;
  }

  /// Helper method to get cell background color
  /// Returns the background color hex value or null if not available
  static int? _getCellBackgroundColor(
    Sheet sheet,
    int rowIndex,
    int columnIndex,
  ) {
    try {
      // Get the cell at the specified position
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(
          columnIndex: columnIndex,
          rowIndex: rowIndex,
        ),
      );

      // Try to get the cell style
      final cellStyle = cell.cellStyle;

      // Try to access backgroundColorHex - the property name may vary
      // From the logs, we can see colors like "FFC8E6C9" and "FFFFEB3B" in CellStyle
      // Try reflection or direct property access
      try {
        // The excel package stores background color in different ways
        // Check if there's a backgroundColor property
        final styleString = cellStyle.toString();

        // Parse the color from the style string (format: "backgroundColorHex: FFC8E6C9")
        final colorMatch = RegExp(
          r'backgroundColorHex:\s*([A-F0-9]+)',
          caseSensitive: false,
        ).firstMatch(styleString);
        if (colorMatch != null) {
          final colorHex = colorMatch.group(1);
          if (colorHex != null && colorHex.isNotEmpty) {
            // Convert hex string to int (add FF alpha if not present)
            String fullHex = colorHex;
            if (fullHex.length == 6) {
              fullHex = 'FF$fullHex'; // Add alpha channel
            }
            // Parse as int (handle both with and without 0x prefix)
            final colorInt = int.tryParse(fullHex, radix: 16);
            if (colorInt != null) {
              return colorInt;
            }
          }
        }
      } catch (e) {
        _logger.d('Error parsing background color from style: $e');
      }

      return null;
    } catch (e) {
      _logger.d(
        'Error getting cell background color at row $rowIndex, col $columnIndex: $e',
      );
      return null;
    }
  }

  /// Helper method to parse price value from Excel cell
  static double _parsePriceValue(dynamic cell) {
    if (cell == null) return 0.0;

    try {
      // Convert everything to string and parse
      String priceStr = _getCellValue(cell);
      if (priceStr.isEmpty) return 0.0;

      // Remove any non-numeric characters except decimal point and comma
      priceStr = priceStr.replaceAll(RegExp(r'[^\d.,]'), '');

      // Replace comma with period for decimal parsing
      priceStr = priceStr.replaceAll(',', '.');

      // Try to parse the string as a double
      final parsed = double.tryParse(priceStr);
      if (parsed != null) {
        return parsed;
      }

      return 0.0;
    } catch (e) {
      _logger.w('Failed to parse price value: $cell, Error: $e');
      return 0.0;
    }
  }

  /// Export items to Excel file
  static Future<void> exportItemsToExcel(
    List<ItemModel> items, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting ${items.length} items to Excel');

      // Create a new Excel document
      final excel = Excel.createExcel();
      final sheet = excel['Items'];

      // Create header row with styling
      final headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.blue,
        fontColorHex: ExcelColor.white,
      );

      final headers = [
        'Supplier Code',
        'Supplier Name',
        'Description',
        'Unit Price',
        'Category',
        'Subcategory',
        'Model Number',
        'Added By',
      ];

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // Add data rows
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        final rowIndex = i + 1;

        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.supplierCode,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.supplierName,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.description,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
            )
            .value = DoubleCellValue(
          item.unitPrice,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.categoryName ?? '',
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.subcategoryName ?? '',
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.modelNumber ?? '',
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          item.addedByUserName,
        );
      }

      // Save the file
      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Failed to encode Excel file');
      }

      final defaultFileName =
          fileName ??
          'items_export_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      if (kIsWeb) {
        // For web, use file_selector to save
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: defaultFileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      } else {
        // For desktop/mobile, use file_selector
        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error exporting items to Excel: $e');
      rethrow;
    }
  }

  /// Export clients to Excel file
  static Future<void> exportClientsToExcel(
    List<ClientModel> clients, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting ${clients.length} clients to Excel');

      // Create a new Excel document
      final excel = Excel.createExcel();
      final sheet = excel['Clients'];

      // Create header row with styling
      final headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.blue,
        fontColorHex: ExcelColor.white,
      );

      final headers = [
        'Name',
        'Address',
        'VAT Number',
        'Contact Person',
        'Phone',
        'Email',
      ];

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // Add data rows
      for (int i = 0; i < clients.length; i++) {
        final client = clients[i];
        final rowIndex = i + 1;

        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.name,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.address,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.vatNumber,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.contactPerson,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.phone,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          client.email,
        );
      }

      // Save the file
      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Failed to encode Excel file');
      }

      final defaultFileName =
          fileName ??
          'clients_export_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      if (kIsWeb) {
        // For web, use file_selector to save
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: defaultFileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      } else {
        // For desktop/mobile, use file_selector
        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error exporting clients to Excel: $e');
      rethrow;
    }
  }

  /// Import clients from Excel/CSV file
  static Future<List<ClientModel>> importClientsFromExcel() async {
    try {
      _logger.i('Starting client import from Excel/CSV');

      // Pick file
      const XTypeGroup typeGroup = XTypeGroup(
        label: 'Excel/CSV Files',
        extensions: ['xlsx', 'xls', 'csv'],
      );

      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (file == null) {
        throw Exception('No file selected');
      }

      final bytes = await file.readAsBytes();
      final excel = Excel.decodeBytes(bytes);

      if (excel.tables.isEmpty) {
        throw Exception('No sheets found in Excel file');
      }

      // Get first sheet
      final sheet = excel.tables[excel.tables.keys.first];
      if (sheet == null) {
        throw Exception('Sheet is empty');
      }

      final clients = <ClientModel>[];

      // Skip header row (row 0)
      for (int rowIndex = 1; rowIndex < sheet.maxRows; rowIndex++) {
        try {
          final row = sheet.rows[rowIndex];

          // Skip empty rows
          if (row.isEmpty ||
              row.every(
                (cell) =>
                    cell?.value == null ||
                    cell!.value.toString().trim().isEmpty,
              )) {
            continue;
          }

          // Extract values (handle null cells)
          final name = row.isNotEmpty
              ? row[0]?.value?.toString().trim() ?? ''
              : '';
          final address = row.length > 1
              ? row[1]?.value?.toString().trim() ?? ''
              : '';
          final vatNumber = row.length > 2
              ? row[2]?.value?.toString().trim() ?? ''
              : '';
          final contactPerson = row.length > 3
              ? row[3]?.value?.toString().trim() ?? ''
              : '';
          final phone = row.length > 4
              ? row[4]?.value?.toString().trim() ?? ''
              : '';
          final email = row.length > 5
              ? row[5]?.value?.toString().trim() ?? ''
              : '';
          final creditLimitStr = row.length > 6
              ? row[6]?.value?.toString().trim() ?? '0'
              : '0';

          // Validate required fields
          if (name.isEmpty || address.isEmpty) {
            _logger.w(
              'Skipping row $rowIndex: Missing required fields (name or address)',
            );
            continue;
          }

          // Parse credit limit
          final creditLimit = double.tryParse(creditLimitStr) ?? 0.0;

          // Create client model
          final client = ClientModel(
            id: const Uuid().v4(),
            name: name,
            address: address,
            vatNumber: vatNumber,
            contactFirstName: contactPerson,
            contactPhone: phone,
            contactEmail: email,
            creditLimit: creditLimit,
          );

          clients.add(client);
        } catch (e) {
          _logger.w('Error parsing row $rowIndex: $e');
          continue;
        }
      }

      _logger.i('Successfully imported ${clients.length} clients');
      return clients;
    } catch (e) {
      _logger.e('Error importing clients from Excel: $e');
      rethrow;
    }
  }

  /// Export quotes to Excel file
  static Future<void> exportQuotesToExcel(
    List<QuoteModel> quotes, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting ${quotes.length} quotes to Excel');

      // Create a new Excel document
      final excel = Excel.createExcel();
      final sheet = excel['Quotes'];

      // Create header row with styling
      final headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.blue,
        fontColorHex: ExcelColor.white,
      );

      final headers = [
        'Quote Number',
        'Date',
        'Client Name',
        'Client Email',
        'Status',
        'Subtotal',
        'Tax',
        'Total',
        'Items Count',
        'Created By',
        'Notes',
      ];

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // Add data rows
      for (int i = 0; i < quotes.length; i++) {
        final quote = quotes[i];
        final rowIndex = i + 1;

        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.docNumber,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.date.toString().split(' ')[0],
        ); // Date only
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.clientName,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.clientContactEmail,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.documentType,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
            )
            .value = DoubleCellValue(
          quote.subTotal,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rowIndex),
            )
            .value = DoubleCellValue(
          quote.vat,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rowIndex),
            )
            .value = DoubleCellValue(
          quote.total,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rowIndex),
            )
            .value = IntCellValue(
          quote.items.length,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.createdByUserName,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: rowIndex),
            )
            .value = TextCellValue(
          quote.remarks,
        );
      }

      // Save the file
      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Failed to encode Excel file');
      }

      final defaultFileName =
          fileName ??
          'quotes_export_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      if (kIsWeb) {
        // For web, use file_selector to save
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: defaultFileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      } else {
        // For desktop/mobile, use file_selector
        final savePath = await getSaveLocation(
          suggestedName: defaultFileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('Excel file saved successfully: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error exporting quotes to Excel: $e');
      rethrow;
    }
  }

  /// Export a single quote to Excel with all details
  static Future<void> exportQuoteToExcel(
    QuoteModel quote,
    List<Map<String, dynamic>> quoteItems,
  ) async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Quote'];

      // Note: setColWidth is not available in excel package 4.0.6
      // Column widths will use default values

      int currentRow = 0;

      // Header styling
      final headerStyle = CellStyle(
        bold: true,
        fontSize: 14,
        backgroundColorHex: ExcelColor.fromHexString('#4A90E2'),
        fontColorHex: ExcelColor.white,
      );

      final labelStyle = CellStyle(bold: true);

      // Title
      var cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
      );
      cell.value = TextCellValue('QUOTE');
      cell.cellStyle = CellStyle(bold: true, fontSize: 18);
      currentRow += 2;

      // Quote Details
      _addLabelValue(
        sheet,
        currentRow++,
        'Quote Number:',
        quote.docNumber,
        labelStyle,
      );
      _addLabelValue(
        sheet,
        currentRow++,
        'Date:',
        quote.date.toString().split(' ')[0],
        labelStyle,
      );
      _addLabelValue(
        sheet,
        currentRow++,
        'Type:',
        quote.documentType,
        labelStyle,
      );
      _addLabelValue(
        sheet,
        currentRow++,
        'Client:',
        quote.clientName,
        labelStyle,
      );
      currentRow++;

      // Line Items Header
      final headers = [
        'Item Code',
        'Description',
        'Quantity',
        'Unit Price',
        'Total',
      ];
      for (int i = 0; i < headers.length; i++) {
        cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: currentRow),
        );
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }
      currentRow++;

      // Line Items
      double subtotal = 0;
      for (var item in quoteItems) {
        final quantity = (item['quantity'] as num?)?.toDouble() ?? 0;
        final unitPrice = (item['unit_price'] as num?)?.toDouble() ?? 0;
        final total = quantity * unitPrice;
        subtotal += total;

        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
            )
            .value = TextCellValue(
          item['item_code']?.toString() ?? '',
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: currentRow),
            )
            .value = TextCellValue(
          item['description']?.toString() ?? '',
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRow),
            )
            .value = DoubleCellValue(
          quantity,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRow),
            )
            .value = DoubleCellValue(
          unitPrice,
        );
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
            )
            .value = DoubleCellValue(
          total,
        );
        currentRow++;
      }

      currentRow++;

      // Totals
      final discount = quote.discount;
      final taxRate = quote.vat; // VAT is the tax rate in QuoteModel
      final taxAmount = (subtotal - discount) * (taxRate / 100);
      final total = subtotal - discount + taxAmount;

      _addLabelValue(
        sheet,
        currentRow++,
        'Subtotal:',
        'R ${subtotal.toStringAsFixed(2)}',
        labelStyle,
      );
      if (discount > 0) {
        _addLabelValue(
          sheet,
          currentRow++,
          'Discount:',
          'R ${discount.toStringAsFixed(2)}',
          labelStyle,
        );
      }
      if (taxRate > 0) {
        _addLabelValue(
          sheet,
          currentRow++,
          'Tax ($taxRate%):',
          'R ${taxAmount.toStringAsFixed(2)}',
          labelStyle,
        );
      }
      _addLabelValue(
        sheet,
        currentRow++,
        'Total:',
        'R ${total.toStringAsFixed(2)}',
        CellStyle(bold: true, fontSize: 12),
      );

      // Save file
      final bytes = excel.encode();
      if (bytes == null) throw Exception('Failed to encode Excel file');

      final fileName =
          'Quote_${quote.docNumber}_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      if (kIsWeb) {
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: fileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('Quote exported to Excel: ${savePath.path}');
        }
      } else {
        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('Quote exported to Excel: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error exporting quote to Excel: $e');
      rethrow;
    }
  }

  /// Helper method to add label-value pairs
  static void _addLabelValue(
    Sheet sheet,
    int row,
    String label,
    String value,
    CellStyle? labelStyle,
  ) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
        .value = TextCellValue(
      label,
    );
    if (labelStyle != null) {
      sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
              .cellStyle =
          labelStyle;
    }
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
        .value = TextCellValue(
      value,
    );
  }

  /// Export Sales Report to Excel
  static Future<void> exportSalesReportToExcel(
    dynamic salesReport, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting sales report to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Sales Report'];

      // Add headers
      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Sales Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      // Add data (simplified - expand based on your report structure)
      sheet.cell(CellIndex.indexByString('A4')).value = TextCellValue(
        'Total Revenue',
      );
      sheet.cell(CellIndex.indexByString('B4')).value = TextCellValue(
        salesReport.toString(),
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'sales_report_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting sales report: $e');
      rethrow;
    }
  }

  /// Export Conversion Report to Excel
  static Future<void> exportConversionReportToExcel(
    dynamic conversionReport, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting conversion report to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Conversion Report'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Conversion Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'conversion_report_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting conversion report: $e');
      rethrow;
    }
  }

  /// Export Revenue Report to Excel
  static Future<void> exportRevenueReportToExcel(
    dynamic revenueReport, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting revenue report to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Revenue Report'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Revenue Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'revenue_report_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting revenue report: $e');
      rethrow;
    }
  }

  /// Export Client Stats to Excel
  static Future<void> exportClientStatsToExcel(
    dynamic clientStats, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting client stats to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Client Stats'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Client Statistics',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'client_stats_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting client stats: $e');
      rethrow;
    }
  }

  /// Export Item Performance to Excel
  static Future<void> exportItemPerformanceToExcel(
    dynamic itemPerformance, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting item performance to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Item Performance'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Item Performance Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'item_performance_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting item performance: $e');
      rethrow;
    }
  }

  /// Export Inventory to Excel
  static Future<void> exportInventoryToExcel(
    dynamic inventory, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting inventory to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['Inventory'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Inventory Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ?? 'inventory_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting inventory: $e');
      rethrow;
    }
  }

  /// Export User Activity to Excel
  static Future<void> exportUserActivityToExcel(
    dynamic userActivity, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting user activity to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['User Activity'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'User Activity Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'user_activity_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting user activity: $e');
      rethrow;
    }
  }

  /// Export User Performance to Excel
  static Future<void> exportUserPerformanceToExcel(
    dynamic userPerformance, {
    String? fileName,
  }) async {
    try {
      _logger.i('Exporting user performance to Excel');
      final excel = Excel.createExcel();
      final sheet = excel['User Performance'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'User Performance Report',
      );
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Generated: ${DateTime.now()}',
      );

      await _saveExcelFile(
        excel,
        fileName ??
            'user_performance_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      );
    } catch (e) {
      _logger.e('Error exporting user performance: $e');
      rethrow;
    }
  }

  /// Helper method to save Excel file
  static Future<void> _saveExcelFile(Excel excel, String fileName) async {
    try {
      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Failed to encode Excel file');
      }

      if (kIsWeb) {
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: fileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('File saved: ${savePath.path}');
        }
      } else {
        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('File saved: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error saving Excel file: $e');
      rethrow;
    }
  }

  /// Download the Excel template for importing products from assets
  /// This uses the pre-formatted template file with Instructions and Products sheets
  static Future<void> downloadImportTemplate() async {
    try {
      _logger.i('Loading import template Excel file from assets');

      // Load the template file from assets
      final ByteData data = await rootBundle.load(
        'assets/templates/Product_Import_Template.xlsx',
      );
      final Uint8List bytes = data.buffer.asUint8List();

      final fileName = 'Product_Import_Template.xlsx';

      if (kIsWeb) {
        // For web, use file_selector to save
        final xFile = XFile.fromData(
          bytes,
          name: fileName,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          await xFile.saveTo(savePath.path);
          _logger.i('Import template saved successfully: ${savePath.path}');
        }
      } else {
        // For desktop/mobile, use file_selector
        final savePath = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: [
            const XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (savePath != null) {
          final file = File(savePath.path);
          await file.writeAsBytes(bytes);
          _logger.i('Import template saved successfully: ${savePath.path}');
        }
      }
    } catch (e) {
      _logger.e('Error loading import template from assets: $e');
      rethrow;
    }
  }
}
