import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/supabase_config.dart';
import '../utils/logger.dart';

/// Script to apply client code generation migration via Supabase Management API
/// This creates the get_next_client_code function and assigns codes to existing clients
Future<void> applyClientCodeMigration() async {
  final logger = Logger.getLogger('ClientCodeMigration');

  try {
    logger.i('Starting client code migration...');

    // Initialize Supabase if not already initialized
    if (!Supabase.instance.isInitialized) {
      await Supabase.initialize(
        url: SupabaseConfig.supabaseUrl,
        anonKey: SupabaseConfig.supabaseAnonKey,
      );
    }

    final supabase = Supabase.instance.client;

    // Step 1: Create sequence for client codes
    logger.i('Step 1: Creating client code sequence...');
    await supabase.rpc<dynamic>(
      'exec',
      params: {
        'sql': 'CREATE SEQUENCE IF NOT EXISTS client_code_seq START WITH 1;',
      },
    );
    logger.i('✓ Sequence created');

    // Step 2: Create the get_next_client_code function
    logger.i('Step 2: Creating get_next_client_code function...');
    await supabase.rpc<dynamic>(
      'exec',
      params: {
        'sql': '''CREATE OR REPLACE FUNCTION get_next_client_code()
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS \$\$
DECLARE
  next_number INTEGER;
  client_code TEXT;
BEGIN
  next_number := nextval('client_code_seq');
  client_code := 'CC' || LPAD(next_number::TEXT, 4, '0');
  RETURN client_code;
END;
\$\$;''',
      },
    );
    logger.i('✓ Function created');

    // Step 3: Get all clients without client codes
    logger.i('Step 3: Fetching clients without client codes...');
    final response = await supabase
        .from('clients')
        .select('id, name')
        .or('client_code.is.null,client_code.eq.');

    final clientsWithoutCodes = response as List<dynamic>;
    logger.i(
      'Found ${clientsWithoutCodes.length} clients without client codes',
    );

    // Step 4: Assign client codes to existing clients
    if (clientsWithoutCodes.isNotEmpty) {
      logger.i('Step 4: Assigning client codes to existing clients...');

      for (var client in clientsWithoutCodes) {
        try {
          // Generate new client code
          final codeResponse = await supabase.rpc<dynamic>(
            'get_next_client_code',
          );
          final newCode = codeResponse as String;

          // Update the client
          await supabase
              .from('clients')
              .update({'client_code': newCode})
              .eq('id', client['id'] as String);

          logger.i('  ✓ Assigned $newCode to ${client['name']}');
        } catch (e) {
          logger.e('  ✗ Failed to assign code to ${client['name']}', e);
        }
      }

      logger.i('✓ Client code assignment complete');
    } else {
      logger.i('✓ All clients already have client codes');
    }

    logger.i('\n✅ Migration completed successfully!');
    logger.i('Total clients updated: ${clientsWithoutCodes.length}');
  } catch (e, stackTrace) {
    logger.e('\n❌ Migration failed', e, stackTrace);
    rethrow;
  }
}

void main() async {
  await applyClientCodeMigration();
}
