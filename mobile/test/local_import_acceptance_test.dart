import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pluris_haven/data/import/import_archive_mapper.dart';
import 'package:pluris_haven/data/import/import_file_decoder.dart';
import 'package:pluris_haven/data/import/import_sources.dart';
import 'package:pluris_haven/data/local/app_database.dart';
import 'package:pluris_haven/data/local/haven_repository.dart';
import 'package:pluris_haven/data/security/archive_encryption.dart';

import 'test_repository.dart';

void main() {
  final exportPath = Platform.environment['PLURIS_SP_EXPORT'];
  final avatarsPath = Platform.environment['PLURIS_SP_AVATARS'];
  final localArchivePath = Platform.environment['PLURIS_HAVEN_ARCHIVE'];
  final encryptedArchivePath =
      Platform.environment['PLURIS_HAVEN_ENCRYPTED_ARCHIVE'];
  final recoveryCodePath = Platform.environment['PLURIS_HAVEN_RECOVERY_CODE'];

  test('local fronting and related data survive encrypted recovery', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    final members = await repository.watchMembers().first;
    final kai = members.singleWhere((member) => member.displayName == 'Kai');
    final river = members.singleWhere(
      (member) => member.displayName == 'River',
    );
    await repository.saveGroup(
      GroupDraft(
        name: 'Day crew',
        isSubsystem: true,
        memberIds: [kai.id, river.id],
      ),
    );
    await repository.setFrontMembers([kai.id]);
    final original = (await repository.watchFrontHistory().first).single;
    await repository.setFrontMembers([kai.id, river.id]);
    await repository.updateFrontHistoryEntry(
      original.id,
      FrontHistoryDraft(
        startedAt: original.startedAt,
        endedAt: null,
        memberIds: [kai.id],
        statusNote: 'Working together',
      ),
    );
    await repository.savePoll(
      const PollDraft(
        question: 'Dinner?',
        kind: PollKind.singleChoice,
        options: ['Soup', 'Rice'],
        restrictVotingToFronters: true,
      ),
    );
    final poll = (await repository.watchPolls().first).single;
    await repository.togglePollOption(poll.id, poll.options.first.id);
    await repository.saveReminder(
      const ReminderDraft(
        title: 'Medication',
        scheduleText: 'Daily at 09:00',
        scheduleKind: 'daily',
        scheduleTime: '09:00',
      ),
    );

    final before = await repository.watchFrontHistory().first;
    expect(before, hasLength(2));
    expect(
      before.singleWhere((entry) => entry.id == original.id).isActive,
      isTrue,
    );
    final code = await generateArchiveRecoveryCode();
    final encrypted = await encryptArchiveJson(
      archiveJson: await repository.buildLocalArchiveJson(),
      recoveryCode: code,
    );
    final archive = await decryptArchiveJson(
      encryptedArchiveJson: encrypted,
      passphrase: code.value,
    );
    final originalRecords = jsonDecode(archive) as Map<String, dynamic>;
    expect(originalRecords['version'], 3);
    expect((originalRecords['groups'] as List).single['is_subsystem'], isTrue);
    await database.close();
    final restoredDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(restoredDatabase.close);
    final restored = testRepository(restoredDatabase);
    await restored.ensureLocalSystem();
    final rehearsal = await restored.rehearseLocalArchiveRestore(archive);
    expect(rehearsal.canRestore, isTrue, reason: rehearsal.error);
    await restored.importLocalArchiveJson(archive);
    final restoredRecords = jsonDecode(
      await restored.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    for (final collection in [
      'members',
      'groups',
      'group_members',
      'reminders',
      'polls',
      'poll_options',
      'poll_votes',
      'fronts',
      'front_members',
    ]) {
      expect(
        restoredRecords[collection],
        originalRecords[collection],
        reason: collection,
      );
    }

    final restoredMembers = await restored.watchMembers().first;
    expect(restoredMembers, hasLength(2));
    final restoredGroup = (await restored.watchGroups().first).single;
    expect(restoredGroup.name, 'Day crew');
    expect(restoredGroup.isSubsystem, isTrue);
    expect(restoredGroup.memberCount, 2);
    expect(
      restoredMembers.every(
        (member) => member.groupIds.contains(restoredGroup.id),
      ),
      isTrue,
    );
    final restoredFronts = await restored.watchFrontHistory().first;
    expect(restoredFronts, hasLength(2));
    final retained = restoredFronts.singleWhere(
      (entry) => entry.id == original.id,
    );
    expect(retained.isActive, isTrue);
    expect(retained.startedAt, original.startedAt);
    expect(retained.statusNote, 'Working together');
    expect((await restored.watchPolls().first).single.selectedCount, 1);
    expect(
      (await restored.watchReminders().first).single.scheduleTime,
      '09:00',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'version 3 rejects missing subsystem data before changing records',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'Keep'));
      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      archive['members'] = [
        {'id': 'imported-member', 'display_name': 'Import'},
      ];
      archive['groups'] = [
        {'id': 'imported-group', 'name': 'Group'},
      ];

      await expectLater(
        repository.importLocalArchiveJson(jsonEncode(archive)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('subsystem flag'),
          ),
        ),
      );
      expect(
        (await repository.watchMembers().first).single.displayName,
        'Keep',
      );
      expect(await repository.watchGroups().first, isEmpty);

      archive['version'] = 2;
      await repository.importLocalArchiveJson(jsonEncode(archive));
      expect(
        (await repository.watchGroups().first).single.isSubsystem,
        isFalse,
      );
    },
  );

  test(
    'empty appearance preferences restore from plain and encrypted archives',
    () async {
      final sourceDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDatabase.close);
      final source = testRepository(sourceDatabase);
      await source.ensureLocalSystem();
      await source.saveMember(const MemberDraft(displayName: 'River'));
      await source.setAppearanceOverrides(const HavenAppearanceOverrides());
      await source.setCustomAccentColor(null);

      final archive = await source.buildLocalArchiveJson();
      final decoded = jsonDecode(archive) as Map<String, dynamic>;
      final preferences = decoded['preferences'] as List<dynamic>;
      expect(
        preferences.where(
          (entry) =>
              entry['key'] == 'appearance_overrides' && entry['value'] == '',
        ),
        hasLength(1),
      );
      expect(
        preferences.where(
          (entry) =>
              entry['key'] == 'custom_accent_hex' && entry['value'] == '',
        ),
        hasLength(1),
      );

      final code = await generateArchiveRecoveryCode();
      final encrypted = await encryptArchiveJson(
        archiveJson: archive,
        recoveryCode: code,
      );
      final decrypted = await decryptArchiveJson(
        encryptedArchiveJson: encrypted,
        passphrase: code.value,
      );
      await sourceDatabase.close();

      for (final archiveText in [archive, decrypted]) {
        final targetDatabase = AppDatabase(NativeDatabase.memory());
        addTearDown(targetDatabase.close);
        final target = testRepository(targetDatabase);
        await target.ensureLocalSystem();
        final rehearsal = await target.rehearseLocalArchiveRestore(archiveText);
        expect(rehearsal.canRestore, isTrue, reason: rehearsal.error);
        await target.importLocalArchiveJson(archiveText);
        expect((await target.watchMembers().first).single.displayName, 'River');
        expect((await target.loadCustomization()).appearance.isEmpty, isTrue);
        expect((await target.loadCustomization()).customAccentHex, isNull);
        await targetDatabase.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'imports and restores a local Simply Plural export without data loss',
    () async {
      final sourceText = await File(exportPath!).readAsString();
      final source = jsonDecode(sourceText) as Map<String, dynamic>;
      final avatarBundle = await decodeImportFileBytes(
        fileName: File(avatarsPath!).uri.pathSegments.last,
        bytes: Uint8List.fromList(await File(avatarsPath).readAsBytes()),
      );
      final normalized = normalizeImportTextToLocalArchive(
        source: ImportSource.simplyPlural,
        fileName: File(exportPath).uri.pathSegments.last,
        text: sourceText,
        avatarAssets: avatarBundle.avatarAssets,
        importedAt: DateTime.utc(2026, 7, 12),
      );
      final normalizedJson = _decodeArchive(normalized.archiveJson);

      expect(
        normalized.counts['members'],
        _collectionLength(source, 'members'),
      );
      expect(normalized.counts['groups'], _collectionLength(source, 'groups'));
      expect(
        normalized.counts['fronts'],
        _collectionLength(source, 'frontHistory'),
      );
      expect(
        normalized.counts['named_fronts'],
        _collectionLength(source, 'frontStatuses'),
      );
      expect(
        normalized.counts['custom_fields'],
        _collectionLength(source, 'customFields'),
      );
      expect(
        normalized.counts['privacy_buckets'],
        _collectionLength(source, 'privacyBuckets'),
      );
      expect(
        normalized.counts['avatar_assets'],
        avatarBundle.avatarAssets.length,
      );

      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      await repository.importLocalArchiveJson(
        normalized.archiveJson,
        source: ImportSource.simplyPlural,
        fileName: normalized.fileName,
      );
      final importedArchive = _decodeArchive(
        await repository.buildLocalArchiveJson(),
      );
      final importedSystem =
          (importedArchive['system'] as Map<String, dynamic>?)!;
      expect(importedSystem['color_hex'], isNotNull);
      expect(importedSystem['avatar_url'], startsWith('local-avatar:'));
      expect(
        _archiveAvatarIds(importedArchive),
        contains(
          (importedSystem['avatar_url'] as String).substring(
            'local-avatar:'.length,
          ),
        ),
      );
      await _expectFrontMemberReferencesValid(database);

      final firstExport = await repository.buildLocalArchiveJson();
      final firstCounts = _archiveCollectionCounts(_decodeArchive(firstExport));
      _expectImportedCounts(firstCounts, normalizedJson);

      await repository.importLocalArchiveJson(
        normalized.archiveJson,
        source: ImportSource.simplyPlural,
        fileName: normalized.fileName,
      );
      final secondExport = await repository.buildLocalArchiveJson();
      expect(
        (_decodeArchive(secondExport)['avatar_assets'] as List),
        isNotEmpty,
      );
      expect(
        _archiveCollectionCounts(_decodeArchive(secondExport)),
        firstCounts,
        reason: 'Re-importing the same external IDs must not duplicate data.',
      );

      final recoveryCode = await generateArchiveRecoveryCode();
      final encrypted = await encryptArchiveJson(
        archiveJson: secondExport,
        recoveryCode: recoveryCode,
      );
      final decrypted = await decryptArchiveJson(
        encryptedArchiveJson: encrypted,
        passphrase: recoveryCode.value,
      );
      expect(_archiveCollectionCounts(_decodeArchive(decrypted)), firstCounts);

      final rehearsal = await repository.rehearseLocalArchiveRestore(
        decrypted,
        fileName: 'acceptance-backup.json',
      );
      expect(rehearsal.canRestore, isTrue, reason: rehearsal.error);
      for (final entry in rehearsal.counts.entries) {
        if (firstCounts.containsKey(entry.key)) {
          expect(entry.value, firstCounts[entry.key], reason: entry.key);
        }
      }

      final restoredDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(restoredDatabase.close);
      final restoredRepository = testRepository(restoredDatabase);
      await restoredRepository.ensureLocalSystem();
      await restoredRepository.importLocalArchiveJson(
        decrypted,
        fileName: 'acceptance-backup.json',
      );
      final restoredArchive = _decodeArchive(
        await restoredRepository.buildLocalArchiveJson(),
      );
      final restoredSystem =
          (restoredArchive['system'] as Map<String, dynamic>?)!;
      expect(restoredSystem['avatar_url'], startsWith('local-avatar:'));
      expect(
        _archiveAvatarIds(restoredArchive),
        contains(
          (restoredSystem['avatar_url'] as String).substring(
            'local-avatar:'.length,
          ),
        ),
      );
      await _expectFrontMemberReferencesValid(restoredDatabase);
      final restoredExport = await restoredRepository.buildLocalArchiveJson();
      expect(
        _archiveCollectionCounts(_decodeArchive(restoredExport)),
        firstCounts,
      );
    },
    skip: exportPath == null || avatarsPath == null
        ? 'Set PLURIS_SP_EXPORT and PLURIS_SP_AVATARS to run this local test.'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'restores and re-exports a user-facing Pluris Haven archive',
    () async {
      final archiveJson = await File(localArchivePath!).readAsString();
      final original = _decodeArchive(archiveJson);
      final originalCounts = _archiveCollectionCounts(original);
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      final rehearsal = await repository.rehearseLocalArchiveRestore(
        archiveJson,
        fileName: File(localArchivePath).uri.pathSegments.last,
      );
      expect(rehearsal.canRestore, isTrue, reason: rehearsal.error);
      await repository.importLocalArchiveJson(
        archiveJson,
        fileName: File(localArchivePath).uri.pathSegments.last,
      );

      final reExportJson = await repository.buildLocalArchiveJson();
      final reExport = _decodeArchive(reExportJson);
      final reExportCounts = _archiveCollectionCounts(reExport);
      for (final entry in originalCounts.entries) {
        if (entry.key != 'import_records') {
          expect(
            reExportCounts[entry.key],
            rehearsal.counts[entry.key] ?? entry.value,
            reason:
                '${entry.key} should preserve valid rows and omit invalid '
                'foreign-key references identified during restore rehearsal',
          );
        }
      }

      final avatarAssets = (reExport['avatar_assets'] as List)
          .cast<Map<String, dynamic>>();
      final assetIds = avatarAssets.map((asset) => asset['id']).toSet();
      final avatarReferences = <Object?>[
        (reExport['system'] as Map<String, dynamic>?)?['avatar_url'],
        for (final member in (reExport['members'] as List))
          (member as Map<String, dynamic>)['avatar_url'],
        for (final front in (reExport['named_fronts'] as List))
          (front as Map<String, dynamic>)['avatar_url'],
      ].whereType<String>();
      for (final reference in avatarReferences) {
        expect(reference, startsWith('local-avatar:'));
        expect(assetIds, contains(reference.substring('local-avatar:'.length)));
      }
      expect(reExportJson, isNot(contains('content://')));
      expect(reExportJson, isNot(contains('file://')));
      expect(reExportJson, isNot(contains('/data/user/')));
    },
    skip: localArchivePath == null
        ? 'Set PLURIS_HAVEN_ARCHIVE to inspect a saved app export.'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'restores records and links written by a supported older release',
    () async {
      final archiveJson = await File(localArchivePath!).readAsString();
      final original = _decodeArchive(archiveJson);
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.importLocalArchiveJson(
        archiveJson,
        strategy: ImportConflictStrategy.create,
      );
      final restored = _decodeArchive(await repository.buildLocalArchiveJson());
      _expectOlderRecordsPreserved(original, restored);
    },
    skip: localArchivePath == null
        ? 'Set PLURIS_HAVEN_ARCHIVE to test an older app export.'
        : false,
  );

  test(
    'decrypts and restores a password archive written by an older release',
    () async {
      final encrypted = await File(encryptedArchivePath!).readAsString();
      final recoveryCode = await File(recoveryCodePath!).readAsString();
      final archiveJson = await decryptArchiveJson(
        encryptedArchiveJson: encrypted,
        passphrase: recoveryCode,
      );
      final original = _decodeArchive(archiveJson);
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.importLocalArchiveJson(
        archiveJson,
        strategy: ImportConflictStrategy.create,
      );
      final restored = _decodeArchive(await repository.buildLocalArchiveJson());
      _expectOlderRecordsPreserved(original, restored);
    },
    skip: encryptedArchivePath == null || recoveryCodePath == null
        ? 'Set PLURIS_HAVEN_ENCRYPTED_ARCHIVE and PLURIS_HAVEN_RECOVERY_CODE.'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

void _expectOlderRecordsPreserved(
  Map<String, dynamic> original,
  Map<String, dynamic> restored,
) {
  for (final collection in [
    'members',
    'groups',
    'group_members',
    'notes',
    'custom_fields',
    'custom_field_values',
    'fronts',
    'front_members',
  ]) {
    final before = (original[collection] as List).cast<Map<String, dynamic>>();
    final after = (restored[collection] as List).cast<Map<String, dynamic>>();
    expect(after, hasLength(before.length), reason: collection);
    for (var index = 0; index < before.length; index++) {
      for (final field in before[index].entries) {
        final originalValue = field.value;
        final restoredValue = after[index][field.key];
        if (field.key.endsWith('_at') && originalValue is String) {
          expect(
            DateTime.parse(restoredValue as String).toUtc(),
            DateTime.parse(originalValue).toUtc(),
            reason: '$collection[$index].${field.key}',
          );
        } else {
          expect(
            restoredValue,
            originalValue,
            reason: '$collection[$index].${field.key}',
          );
        }
      }
    }
  }
}

Map<String, dynamic> _decodeArchive(String text) =>
    jsonDecode(text) as Map<String, dynamic>;

int _collectionLength(Map<String, dynamic> source, String key) {
  final value = source[key];
  return value is List ? value.length : 0;
}

Map<String, int> _archiveCollectionCounts(Map<String, dynamic> archive) => {
  for (final entry in archive.entries)
    if (entry.value is List && entry.key != 'import_records')
      entry.key: (entry.value as List).length,
};

Set<String> _archiveAvatarIds(Map<String, dynamic> archive) =>
    (archive['avatar_assets'] as List<Object?>)
        .whereType<Map<String, Object?>>()
        .map((asset) => asset['id'])
        .whereType<String>()
        .toSet();

void _expectImportedCounts(
  Map<String, int> imported,
  Map<String, dynamic> normalized,
) {
  for (final entry in normalized.entries) {
    final value = entry.value;
    if (value is List &&
        entry.key != 'avatar_assets' &&
        entry.key != 'import_records') {
      expect(imported[entry.key], value.length, reason: entry.key);
    }
  }
}

Future<void> _expectFrontMemberReferencesValid(AppDatabase database) async {
  final members = await database.select(database.members).get();
  final fronts = await database.select(database.frontSessions).get();
  final links = await database.select(database.frontSessionMembers).get();
  final memberIds = members.map((member) => member.id).toSet();
  final frontIds = fronts.map((front) => front.id).toSet();

  expect(links.every((link) => memberIds.contains(link.memberId)), isTrue);
  expect(links.every((link) => frontIds.contains(link.sessionId)), isTrue);
}
