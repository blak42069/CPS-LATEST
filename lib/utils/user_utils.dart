import 'package:supabase_flutter/supabase_flutter.dart';

Future<String?> resolveUsersIdFromAuthId(SupabaseClient supabase, String authId) async {
  try {
    final byAuthId = await supabase.from('users').select('id').eq('auth_id', authId).maybeSingle();
    if (byAuthId != null && byAuthId['id'] != null) {
      return byAuthId['id'] as String;
    }
  } catch (_) {}
  try {
    final byId = await supabase.from('users').select('id').eq('id', authId).maybeSingle();
    if (byId != null && byId['id'] != null) {
      return byId['id'] as String;
    }
  } catch (_) {}
  return null;
}
