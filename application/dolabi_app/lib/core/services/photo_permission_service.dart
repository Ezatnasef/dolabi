import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

abstract final class PhotoPermissionService {
  static Future<PermissionStatus> request({required bool camera}) {
    if (kIsWeb ||
        (!camera && defaultTargetPlatform == TargetPlatform.android)) {
      return Future.value(PermissionStatus.granted);
    }
    return (camera ? Permission.camera : Permission.photos).request();
  }
}
