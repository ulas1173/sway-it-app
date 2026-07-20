// ignore_for_file: avoid_print
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  await Supabase.initialize(
    url: 'https://clbkltwjlysmqmbtczfe.supabase.co',
    publishableKey: 'sb_publishable_Fremw-HJkAo8q5n9pws8Og_AeW07Emw',
  );
  
  final supabase = Supabase.instance.client;
  try {
    final res = await supabase.from('follows').select('follower_id, profiles!follows_follower_id_fkey!inner(id, username)').limit(1);
    print('SUCCESS: $res');
  } catch (e) {
    print('ERROR follows_follower_id_fkey: $e');
  }
  
  try {
    final res = await supabase.from('follows').select('follower_id, profiles!follows_follower_id_fkey(id, username)').limit(1);
    print('SUCCESS no inner: $res');
  } catch (e) {
    print('ERROR no inner: $e');
  }
}
