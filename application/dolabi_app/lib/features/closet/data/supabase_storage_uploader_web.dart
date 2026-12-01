import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<String?> uploadWardrobeImage(
  SupabaseClient client,
  String userId,
  String localPath,
  String remoteName,
) async {
  final bytes = await XFile(localPath).readAsBytes();
  if (bytes.isEmpty) return null;
  const extension = '.jpg';
  final remotePath = '$userId/$remoteName$extension';
  await client.storage.from('wardrobe-media').uploadBinary(
        remotePath,
        bytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          upsert: true,
        ),
      );
  return remotePath;
}
