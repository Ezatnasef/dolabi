import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:supabase_flutter/supabase_flutter.dart';

Future<String?> uploadWardrobeImage(
  SupabaseClient client,
  String userId,
  String localPath,
  String remoteName,
) async {
  final file = File(localPath);
  if (!await file.exists()) return null;
  final extension = path.extension(localPath).toLowerCase();
  final remotePath = '$userId/$remoteName$extension';
  await client.storage.from('wardrobe-media').upload(
        remotePath,
        file,
        fileOptions: const FileOptions(upsert: true),
      );
  return remotePath;
}
