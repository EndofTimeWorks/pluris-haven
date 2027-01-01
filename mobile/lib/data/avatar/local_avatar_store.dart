import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../security/local_file_permissions.dart';
import '../security/master_key_store.dart';

const localAvatarReferencePrefix = 'local-avatar:';
const _maximumCachedAvatarBytes = 16 * 1024 * 1024;

final class LocalAvatarStore {
  LocalAvatarStore({HavenMasterKeyStore? keyStore, this._rootDirectory})
    : _keyStore = keyStore ?? HavenMasterKeyStore();

  final HavenMasterKeyStore _keyStore;
  final Future<Directory> Function()? _rootDirectory;
  late final Future<Directory> _resolvedRoot = _openRoot();
  final Map<String, Uint8List> _readCache = {};
  var _cachedBytes = 0;
  static var _mutationVersion = 0;
  var _seenMutationVersion = 0;

  Future<Uint8List?> read(String reference) async {
    _refreshCache();
    final cached = _readCache.remove(reference);
    if (cached != null) {
      _readCache[reference] = cached;
      return cached;
    }
    final file = await _fileForReference(reference);
    if (file == null || !await file.exists()) return null;
    final stored = await file.readAsBytes();
    final bytes = _isEncrypted(stored)
        ? Uint8List.fromList(
            await (await _keyStore.loadOrCreateCrypto()).decryptBytes(
              utf8.decode(stored),
              aad: utf8.encode('avatar:${file.uri.pathSegments.last}'),
            ),
          )
        : stored;
    _cache(reference, bytes);
    return bytes;
  }

  Future<void> write(String fileName, Uint8List bytes) async {
    if (!_validFileName(fileName)) {
      throw ArgumentError.value(
        fileName,
        'fileName',
        'Invalid avatar filename.',
      );
    }
    final file = await _fileForName(fileName);
    final encrypted = await (await _keyStore.loadOrCreateCrypto()).encryptBytes(
      bytes,
      aad: utf8.encode('avatar:$fileName'),
    );
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsBytes(utf8.encode(encrypted), flush: true);
    await protectLocalFile(temporary);
    await temporary.rename(file.path);
    _mutationVersion += 1;
    _refreshCache();
  }

  Future<void> delete(String reference) async {
    final file = await _fileForReference(reference);
    if (file == null) return;
    if (await file.exists()) await file.delete();
    _mutationVersion += 1;
    _refreshCache();
  }

  Future<bool> exists(String reference) async {
    final file = await _fileForReference(reference);
    return file != null && await file.exists();
  }

  Future<void> migrateLegacyFiles() async {
    final root = await _root();
    if (!await root.exists()) return;
    final files = (await root.list().toList()).whereType<File>().toList();
    for (final file in files) {
      final stored = await file.readAsBytes();
      if (_isEncrypted(stored)) continue;
      await write(file.uri.pathSegments.last, stored);
    }
  }

  Future<File?> _fileForReference(String reference) async {
    if (!reference.startsWith(localAvatarReferencePrefix)) return null;
    final name = reference.substring(localAvatarReferencePrefix.length).trim();
    if (!_validFileName(name)) return null;
    return _fileForName(name);
  }

  Future<File> _fileForName(String name) async =>
      File('${(await _root()).path}/$name');

  Future<Directory> _root() => _resolvedRoot;

  Future<Directory> _openRoot() async {
    final configured = _rootDirectory;
    if (configured != null) {
      final root = await configured();
      if (!await root.exists()) await root.create(recursive: true);
      await _protectRoot(root);
      return root;
    }
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } on Object {
      base = Directory('${Directory.systemTemp.path}/pluris-haven-test');
    }
    final root = Directory('${base.path}/avatars');
    if (!await root.exists()) await root.create(recursive: true);
    await _protectRoot(root);
    return root;
  }

  Future<void> _protectRoot(Directory root) async {
    await protectLocalDirectory(root);
    if (!Platform.isLinux) return;
    await for (final entry in root.list()) {
      if (entry is File) await protectLocalFile(entry);
    }
  }

  bool _isEncrypted(Uint8List bytes) =>
      bytes.length >= 3 && bytes[0] == 118 && bytes[1] == 50 && bytes[2] == 58;

  bool _validFileName(String name) =>
      name.isNotEmpty && !name.contains('/') && !name.contains('\\');

  void _cache(String reference, Uint8List bytes) {
    if (bytes.length > _maximumCachedAvatarBytes) return;
    while (_cachedBytes + bytes.length > _maximumCachedAvatarBytes &&
        _readCache.isNotEmpty) {
      _evict(_readCache.keys.first);
    }
    _readCache[reference] = bytes;
    _cachedBytes += bytes.length;
  }

  void _refreshCache() {
    if (_seenMutationVersion == _mutationVersion) return;
    _readCache.clear();
    _cachedBytes = 0;
    _seenMutationVersion = _mutationVersion;
  }

  void _evict(String reference) {
    final existing = _readCache.remove(reference);
    if (existing != null) _cachedBytes -= existing.length;
  }
}
