part of 'openwebui_accounts_storage_test.dart';

/// Refuses writes to [refusedKey], and reads of [unreadableKey], once set,
/// as a locked Keychain does; [refusedOnceKey] refuses its next write only.
/// With [failNextRegistryWrite], fails the next write of the saved-server
/// registry once, as a briefly unavailable one does.
final class _RefusingSecureStore extends InMemorySecureKeyValueStore {
  String? refusedKey;
  String? refusedOnceKey;
  String? unreadableKey;
  var failNextRegistryWrite = false;
  bool refusesDeleteAll = false;
  String? refusedDeleteKey;

  @override
  Future<void> delete({required String key}) {
    if (key == refusedDeleteKey) throw StateError('keychain refused to delete');
    return super.delete(key: key);
  }

  /// Runs before each write, and refuses it by throwing.
  void Function(String key)? beforeWrite;

  @override
  Future<void> deleteAll() {
    if (refusesDeleteAll) throw StateError('keychain refused to clear');
    return super.deleteAll();
  }

  @override
  Future<void> write({required String key, required String? value}) {
    beforeWrite?.call(key);
    if (key == refusedKey) throw StateError('keychain refused $key');
    if (key == refusedOnceKey) {
      refusedOnceKey = null;
      throw StateError('keychain refused $key');
    }
    if (failNextRegistryWrite && key == 'openwebui_registry_v1') {
      failNextRegistryWrite = false;
      throw StateError('Keychain unavailable');
    }
    return super.write(key: key, value: value);
  }

  @override
  Future<String?> read({required String key}) {
    if (key == unreadableKey) throw StateError('keychain locked');
    return super.read(key: key);
  }
}
