import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:excel/excel.dart';
import 'package:file_selector/file_selector.dart';
import 'package:uuid/uuid.dart';
import '../models/client_model.dart';
import '../services/client_service.dart';
import '../utils/logger.dart';

/// Service for importing clients from Excel
class ClientImportService {
  static final Logger _logger = Logger('ClientImportService');
  final ClientService _clientService = ClientService();

  /// Pick an Excel file
  Future<XFile?> pickExcelFile() async {
    try {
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

  /// Parse Excel file and extract client data
  Future<List<Map<String, dynamic>>> parseExcelFile(XFile file) async {
    try {
      // On web, use XFile.readAsBytes() directly; on other platforms, use File
      final bytes = kIsWeb 
          ? await file.readAsBytes()
          : await File(file.path).readAsBytes();
      final excel = Excel.decodeBytes(bytes);

      final sheet = excel.tables.keys.first;
      final table = excel.tables[sheet];

      if (table == null) {
        throw Exception('No data found in Excel file');
      }

      final List<Map<String, dynamic>> clients = [];

      // Expected columns: Name, Contact Person, Email, Phone, Address, City, Province, Postal Code
      // First row is header
      for (int rowIndex = 1; rowIndex < table.maxRows; rowIndex++) {
        final row = table.rows[rowIndex];

        if (row.isEmpty || row.length < 2) continue;

        final name = _getCellValue(row[0]);
        if (name.isEmpty) continue; // Skip rows without name

        clients.add({
          'name': name,
          'contact_person': row.length > 1 ? _getCellValue(row[1]) : '',
          'email': row.length > 2 ? _getCellValue(row[2]) : '',
          'phone': row.length > 3 ? _getCellValue(row[3]) : '',
          'address': row.length > 4 ? _getCellValue(row[4]) : '',
          'city': row.length > 5 ? _getCellValue(row[5]) : '',
          'province': row.length > 6 ? _getCellValue(row[6]) : '',
          'postal_code': row.length > 7 ? _getCellValue(row[7]) : '',
        });
      }

      return clients;
    } catch (e) {
      _logger.e('Error parsing Excel file: $e');
      rethrow;
    }
  }

  /// Get cell value as string
  String _getCellValue(Data? cell) {
    if (cell == null || cell.value == null) return '';
    return cell.value.toString().trim();
  }

  /// Validate import data
  Future<Map<String, dynamic>> validateImportData(
    List<Map<String, dynamic>> data,
  ) async {
    final List<String> errors = [];
    final List<String> warnings = [];
    final List<Map<String, dynamic>> duplicates = [];

    // Get existing clients
    final existingClients = await _clientService.getAllClients();
    final existingNames = existingClients
        .map((c) => c.name.toLowerCase())
        .toSet();

    for (int i = 0; i < data.length; i++) {
      final client = data[i];
      final rowNum = i + 2; // +2 because Excel is 1-indexed and we skip header

      // Validate required fields
      if (client['name'] == null || client['name'].toString().isEmpty) {
        errors.add('Row $rowNum: Client name is required');
      }

      // Check for duplicates in existing data
      if (client['name'] != null &&
          existingNames.contains(client['name'].toString().toLowerCase())) {
        duplicates.add({
          'row': rowNum,
          'name': client['name'],
          'action': 'skip', // Default action
        });
      }

      // Validate email format if provided
      if (client['email'] != null && client['email'].toString().isNotEmpty) {
        final email = client['email'].toString();
        if (!_isValidEmail(email)) {
          warnings.add('Row $rowNum: Invalid email format: $email');
        }
      }

      // Validate phone format if provided
      if (client['phone'] != null && client['phone'].toString().isNotEmpty) {
        final phone = client['phone'].toString();
        if (!_isValidPhone(phone)) {
          warnings.add('Row $rowNum: Invalid phone format: $phone');
        }
      }
    }

    return {
      'valid': errors.isEmpty,
      'errors': errors,
      'warnings': warnings,
      'duplicates': duplicates,
      'total_rows': data.length,
      'valid_rows': data.length - duplicates.length,
    };
  }

  /// Import clients with duplicate handling
  Future<Map<String, dynamic>> importClients({
    required List<Map<String, dynamic>> data,
    required String userId,
    String duplicateAction = 'skip', // 'skip', 'update', 'create_new'
  }) async {
    int successCount = 0;
    int skipCount = 0;
    int updateCount = 0;
    int errorCount = 0;
    final List<String> errors = [];

    // Get existing clients for duplicate checking
    final existingClients = await _clientService.getAllClients();
    final Map<String, ClientModel> existingClientMap = {
      for (var c in existingClients) c.name.toLowerCase(): c,
    };

    for (final clientData in data) {
      try {
        final name = clientData['name'].toString();
        final nameLower = name.toLowerCase();

        // Check for duplicate
        if (existingClientMap.containsKey(nameLower)) {
          if (duplicateAction == 'skip') {
            skipCount++;
            continue;
          } else if (duplicateAction == 'update') {
            // Update existing client
            final existing = existingClientMap[nameLower]!;
            final updated = existing.copyWith(
              contactPerson: clientData['contact_person']?.toString() ?? '',
              email: clientData['email']?.toString() ?? '',
              phone: clientData['phone']?.toString() ?? '',
              address: clientData['address']?.toString() ?? '',
              location: clientData['city']?.toString() ?? '',
            );
            await _clientService.updateClient(updated);
            updateCount++;
            continue;
          }
          // If 'create_new', fall through to create with modified name
        }

        // Create new client
        final client = ClientModel(
          id: const Uuid().v4(),
          clientCode: await _generateClientCode(),
          name: name,
          contactPerson: clientData['contact_person']?.toString() ?? '',
          email: clientData['email']?.toString() ?? '',
          phone: clientData['phone']?.toString() ?? '',
          address: clientData['address']?.toString() ?? '',
          location: clientData['city']?.toString() ?? '',
        );

        await _clientService.addClient(client);
        successCount++;
      } catch (e) {
        errorCount++;
        errors.add('Failed to import ${clientData['name']}: ${e.toString()}');
        _logger.e('Import error: $e');
      }
    }

    return {
      'success': successCount,
      'skipped': skipCount,
      'updated': updateCount,
      'errors': errorCount,
      'error_messages': errors,
      'total': data.length,
    };
  }

  /// Generate unique client code
  Future<String> _generateClientCode() async {
    final existingClients = await _clientService.getAllClients();
    final existingCodes = existingClients.map((c) => c.clientCode).toSet();

    int counter = existingClients.length + 1;
    String code;

    do {
      code = 'CC${counter.toString().padLeft(4, '0')}';
      counter++;
    } while (existingCodes.contains(code));

    return code;
  }

  /// Validate email format
  bool _isValidEmail(String email) {
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return emailRegex.hasMatch(email);
  }

  /// Validate phone format
  bool _isValidPhone(String phone) {
    // Remove common separators
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    // Check if it's all digits and reasonable length
    return RegExp(r'^\d{7,15}$').hasMatch(cleaned);
  }

  /// Export template Excel file
  Future<void> exportTemplate() async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Clients'];

      // Add headers
      sheet.appendRow([
        TextCellValue('Name *'),
        TextCellValue('Contact Person'),
        TextCellValue('Email'),
        TextCellValue('Phone'),
        TextCellValue('Address'),
        TextCellValue('City'),
        TextCellValue('Province'),
        TextCellValue('Postal Code'),
      ]);

      // Add example row
      sheet.appendRow([
        TextCellValue('Example Company Ltd'),
        TextCellValue('John Doe'),
        TextCellValue('john@example.com'),
        TextCellValue('0123456789'),
        TextCellValue('123 Main Street'),
        TextCellValue('Johannesburg'),
        TextCellValue('Gauteng'),
        TextCellValue('2000'),
      ]);

      // Save file
      final bytes = excel.encode();
      if (bytes != null) {
        final path = await getSaveLocation(
          suggestedName: 'client_import_template.xlsx',
          acceptedTypeGroups: [
            XTypeGroup(label: 'Excel Files', extensions: ['xlsx']),
          ],
        );

        if (path != null) {
          final file = File(path.path);
          await file.writeAsBytes(bytes);
        }
      }
    } catch (e) {
      _logger.e('Error exporting template: $e');
      rethrow;
    }
  }
}
