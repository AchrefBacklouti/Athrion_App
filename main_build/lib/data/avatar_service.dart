import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Controllers/user_provider.dart';

/// Stores the user's profile picture on-device, keyed by user ID.
/// Bytes are kept in Hive (not a file path) so the image survives the OS
/// clearing image_picker's temp cache.
class AvatarService {
  static const String _boxName = 'profile_avatar';

  /// Current user's avatar bytes, or null when none is set.
  static final ValueNotifier<Uint8List?> avatar = ValueNotifier<Uint8List?>(
    null,
  );

  static Box<Uint8List> get _box => Hive.box<Uint8List>(_boxName);

  static Future<void> init() async {
    await Hive.openBox<Uint8List>(_boxName);
    // Follow login / logout / profile reloads.
    final users = UserProvider.instance;
    users.addListener(() => load(users.userProfile?.userId));
    load(users.userProfile?.userId);
  }

  /// Load the stored avatar for [userId] into [avatar].
  static void load(String? userId) {
    avatar.value = userId == null ? null : _box.get(userId);
  }

  static Future<void> save(String userId, Uint8List bytes) async {
    await _box.put(userId, bytes);
    avatar.value = bytes;
  }

  static Future<void> remove(String userId) async {
    await _box.delete(userId);
    avatar.value = null;
  }
}
