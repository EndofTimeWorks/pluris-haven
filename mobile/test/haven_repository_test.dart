import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pluris_haven/data/import/import_archive_mapper.dart';
import 'package:pluris_haven/data/import/import_file_decoder.dart';
import 'package:pluris_haven/data/import/import_preview.dart';
import 'package:pluris_haven/data/import/import_sources.dart';
import 'package:pluris_haven/data/local/app_database.dart';
import 'package:pluris_haven/data/local/haven_repository.dart';
import 'package:pluris_haven/data/security/haven_crypto.dart';

import 'test_repository.dart';

void main() {
  test('multiple weekly reminder days survive archive recovery', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    final mask = (1 << 0) | (1 << 4);
    await repository.saveReminder(
      ReminderDraft(
        title: 'Medication',
        scheduleText: 'Weekly on Monday, Friday at 08:30',
        scheduleKind: 'weekly',
        scheduleTime: '08:30',
        scheduleDowMask: mask,
      ),
    );
    final archive = await repository.buildLocalArchiveJson();
    expect(
      (jsonDecode(archive)
          as Map<String, dynamic>)['reminders'][0]['schedule_dow_mask'],
      mask,
    );
    await database.close();

    final restoredDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(restoredDatabase.close);
    final restored = testRepository(restoredDatabase);
    await restored.ensureLocalSystem();
    await restored.importLocalArchiveJson(archive);
    final reminder = (await restored.watchReminders().first).single;
    expect(reminder.scheduleKind, 'weekly');
    expect(reminder.scheduleDowMask, mask);
    expect(reminder.scheduleTime, '08:30');
  });

  test('weekly reminders require at least one valid weekday', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await expectLater(
      repository.saveReminder(
        const ReminderDraft(
          title: 'Medication',
          scheduleText: 'Weekly',
          scheduleKind: 'weekly',
          scheduleTime: '08:30',
          scheduleDowMask: 0,
        ),
      ),
      throwsFormatException,
    );
    expect(await repository.watchReminders().first, isEmpty);
  });

  test('member poll votes stay attributed through local recovery', () async {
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
    await repository.setFrontMembers([kai.id, river.id]);
    await repository.savePoll(
      const PollDraft(
        question: 'Dinner?',
        kind: PollKind.singleChoice,
        voteMode: PollVoteMode.perMember,
        options: ['Soup', 'Rice'],
        restrictVotingToFronters: true,
      ),
    );
    var poll = (await repository.watchPolls().first).single;
    await repository.togglePollOption(
      poll.id,
      poll.options.first.id,
      memberId: kai.id,
    );
    await repository.togglePollOption(
      poll.id,
      poll.options.last.id,
      memberId: river.id,
    );
    poll = (await repository.watchPolls().first).single;
    expect(poll.selectedCount, 2);
    expect(poll.options.first.memberIds, {kai.id});
    expect(poll.options.last.memberIds, {river.id});
    expect(
      (await repository.watchPollVoteEvents(poll.id).first).map(
        (event) => event.memberId,
      ),
      containsAll([kai.id, river.id]),
    );

    final archive = await repository.buildLocalArchiveJson();
    await database.close();
    final freshDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(freshDatabase.close);
    final fresh = testRepository(freshDatabase);
    await fresh.ensureLocalSystem();
    await fresh.importLocalArchiveJson(archive);
    final restored = (await fresh.watchPolls().first).single;
    expect(restored.voteMode, PollVoteMode.perMember);
    expect(restored.options.first.memberIds, {kai.id});
    expect(restored.options.last.memberIds, {river.id});
  });

  test('edited reminder time survives export and fresh restore', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    final id = await repository.saveReminder(
      const ReminderDraft(
        title: 'Meds',
        scheduleText: 'Daily at 09:00',
        scheduleKind: 'daily',
        scheduleTime: '09:00',
      ),
    );
    expect(id, isNotNull);
    await repository.saveReminder(
      const ReminderDraft(
        title: 'Meds',
        scheduleText: 'Daily at 10:15',
        scheduleKind: 'daily',
        scheduleTime: '10:15',
      ),
      reminderId: id,
    );
    expect(
      (await repository.watchReminders().first).single.scheduleTime,
      '10:15',
    );
    final archive = await repository.buildLocalArchiveJson();
    expect(
      (jsonDecode(archive)
          as Map<String, dynamic>)['reminders'][0]['schedule_time'],
      '10:15',
    );

    await database.close();
    final freshDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(freshDatabase.close);
    final fresh = testRepository(freshDatabase);
    await fresh.ensureLocalSystem();
    await fresh.importLocalArchiveJson(
      archive,
      strategy: ImportConflictStrategy.update,
    );
    expect((await fresh.watchReminders().first).single.scheduleTime, '10:15');
  });

  test('Skip and foreign imports preserve the local system profile', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.updateSystemProfile(
      const SystemProfileDraft(
        name: 'Local name',
        description: 'Private local profile',
      ),
    );
    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    (archive['system'] as Map<String, dynamic>)['name'] = 'Imported name';

    for (final strategy in ImportConflictStrategy.values.where(
      (strategy) => strategy != ImportConflictStrategy.prompt,
    )) {
      await repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: strategy,
        source: ImportSource.pluralSpace,
      );
      expect(
        (await repository.loadHomeSnapshot()).systemName,
        'Local name',
        reason: 'foreign import with $strategy',
      );
    }
    await repository.importLocalArchiveJson(
      jsonEncode(archive),
      strategy: ImportConflictStrategy.skip,
    );
    expect((await repository.loadHomeSnapshot()).systemName, 'Local name');
    await repository.importLocalArchiveJson(
      jsonEncode(archive),
      strategy: ImportConflictStrategy.create,
    );
    expect((await repository.loadHomeSnapshot()).systemName, 'Local name');
    await repository.importLocalArchiveJson(
      jsonEncode(archive),
      strategy: ImportConflictStrategy.update,
    );
    expect((await repository.loadHomeSnapshot()).systemName, 'Imported name');
  });

  test(
    'keeps locally purged members terminal during archive updates',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(
        const MemberDraft(
          displayName: 'Private member',
          description: 'private',
        ),
      );
      final member = (await repository.watchMembers().first).single;
      final archive = await repository.buildLocalArchiveJson();

      await repository.deleteMember(member.id);
      await repository.purgeMember(member.id);
      await repository.importLocalArchiveJson(
        archive,
        strategy: ImportConflictStrategy.update,
        fileName: 'older-backup.json',
      );

      final tombstone = await (database.select(
        database.members,
      )..where((row) => row.id.equals(member.id))).getSingle();
      expect(tombstone.purgedAt, isNotNull);
      expect(tombstone.description, isNull);
      expect(await repository.watchMembers().first, isEmpty);
    },
  );

  test(
    'keeps locally purged messages terminal during archive updates',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMessage(const MessageDraft(body: 'Private message'));
      final message = (await repository.watchMessages().first).single;
      final archive = await repository.buildLocalArchiveJson();

      await repository.deleteMessage(message.id);
      await repository.purgeMessage(message.id);
      await repository.importLocalArchiveJson(
        archive,
        strategy: ImportConflictStrategy.update,
        fileName: 'older-backup.json',
      );

      final tombstone = await (database.select(
        database.messages,
      )..where((row) => row.id.equals(message.id))).getSingle();
      expect(tombstone.purgedAt, isNotNull);
      expect(await repository.watchMessages().first, isEmpty);
      expect(await repository.watchDeletedMessages().first, isEmpty);
    },
  );

  test('preserves extensible custom fields and typed values', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();
    await source.saveCustomField(
      const CustomFieldDraft(
        name: 'Energy profile',
        fieldType: 'prism.slider',
        privacy: 'trusted',
        configuration: {'minimum': 0, 'maximum': 10, 'icon': 'battery'},
      ),
    );

    final field = (await source.watchCustomFields().first).single;
    expect(field.fieldType, 'prism.slider');
    expect(field.configuration['maximum'], 10);
    await source.setCustomFieldValue(
      fieldId: field.id,
      memberId: null,
      value: const {'value': 7, 'unit': 'levels'},
    );

    final stored = (await source.watchCustomFieldValues().first).single;
    expect(stored.value, const {'value': 7, 'unit': 'levels'});
    final rawField = await sourceDatabase
        .select(sourceDatabase.customFieldDefinitions)
        .getSingle();
    final rawValue = await sourceDatabase
        .select(sourceDatabase.customFieldValues)
        .getSingle();
    expect(rawField.configuration, isNot(contains('battery')));
    expect(rawValue.value, isNot(contains('levels')));

    final archive = await source.buildLocalArchiveJson();
    await sourceDatabase.close();
    final decoded = jsonDecode(archive) as Map<String, dynamic>;
    expect(
      (decoded['custom_fields'] as List).single['configuration'],
      containsPair('icon', 'battery'),
    );
    expect((decoded['custom_field_values'] as List).single['value'], const {
      'value': 7,
      'unit': 'levels',
    });

    final targetDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDatabase.close);
    final target = testRepository(targetDatabase);
    await target.ensureLocalSystem();
    await target.importLocalArchiveJson(
      archive,
      fileName: 'custom-fields.json',
    );

    final restoredField = (await target.watchCustomFields().first).single;
    final restoredValue = (await target.watchCustomFieldValues().first).single;
    expect(restoredField.fieldType, 'prism.slider');
    expect(restoredField.configuration, field.configuration);
    expect(restoredValue.value, stored.value);
  });

  test('decrypts only scoped custom field values', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = _CountingHavenCrypto();
    final repository = LocalHavenRepository(database, crypto: crypto);
    await repository.ensureLocalSystem();

    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Juniper'));
    final members = await repository.watchMembers().first;
    final river = members.singleWhere(
      (member) => member.displayName == 'River',
    );
    final juniper = members.singleWhere(
      (member) => member.displayName == 'Juniper',
    );

    await repository.saveCustomField(const CustomFieldDraft(name: 'Mood'));
    await repository.saveCustomField(const CustomFieldDraft(name: 'Energy'));
    final fields = await repository.watchCustomFields().first;
    final mood = fields.singleWhere((field) => field.name == 'Mood');
    final energy = fields.singleWhere((field) => field.name == 'Energy');

    await repository.setCustomFieldValue(
      fieldId: mood.id,
      memberId: river.id,
      value: 'calm',
    );
    await repository.setCustomFieldValue(
      fieldId: mood.id,
      memberId: juniper.id,
      value: 'focused',
    );
    await repository.setCustomFieldValue(
      fieldId: energy.id,
      memberId: river.id,
      value: 7,
    );

    crypto.decryptCalls = 0;
    expect(
      await repository.watchCustomFieldValues(fieldId: mood.id).first,
      hasLength(2),
    );
    expect(crypto.decryptCalls, 2);

    expect(
      await repository.watchCustomFieldValues(memberId: river.id).first,
      hasLength(2),
    );

    expect(
      await repository
          .watchCustomFieldValues(fieldId: mood.id, memberId: river.id)
          .first,
      hasLength(1),
    );
  });

  test(
    'preflights populated custom-field type changes without reinterpretation',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveCustomField(
        const CustomFieldDraft(name: 'Biography', fieldType: 'text'),
      );
      final field = (await repository.watchCustomFields().first).single;
      await repository.setCustomFieldValue(
        fieldId: field.id,
        memberId: null,
        value: 'exact source text',
      );

      final textLike = await repository.previewCustomFieldTypeChange(
        field.id,
        'markdown',
      );
      expect(textLike.canApply, isTrue);
      expect(textLike.losslessValueIds, hasLength(1));
      expect(textLike.values.single.sourceValue, 'exact source text');
      expect(textLike.values.single.requiresResolution, isFalse);
      await repository.updateCustomField(
        field.id,
        const CustomFieldDraft(name: 'Biography', fieldType: 'markdown'),
      );
      final migratedField = (await repository.watchCustomFields().first).single;
      expect(migratedField.fieldType, 'markdown');
      expect(
        migratedField.configuration['_pluris_type_migrations'],
        isA<List>().having((history) => history, 'history', hasLength(1)),
      );
      expect(
        (await repository.watchCustomFieldValues().first).single.value,
        'exact source text',
      );
      final migratedArchive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      expect(
        migratedArchive['custom_field_value_migration_provenance'],
        contains(
          allOf(
            containsPair('source_type', 'text'),
            containsPair('source_value', 'exact source text'),
          ),
        ),
      );

      final number = await repository.previewCustomFieldTypeChange(
        field.id,
        'number',
      );
      expect(number.canApply, isFalse);
      expect(number.unresolvedValueIds, hasLength(1));
      await expectLater(
        repository.updateCustomField(
          field.id,
          const CustomFieldDraft(name: 'Biography', fieldType: 'number'),
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        (await repository.watchCustomFields().first).single.fieldType,
        'markdown',
      );
      expect(
        (await repository.watchCustomFieldValues().first).single.value,
        'exact source text',
      );
    },
  );

  test('a resolved value can change a text custom field to a date', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    final member = (await repository.watchMembers().first).single;
    await repository.saveCustomField(
      const CustomFieldDraft(name: 'Anniversary', fieldType: 'text'),
    );
    final field = (await repository.watchCustomFields().first).single;
    await repository.setCustomFieldValue(
      fieldId: field.id,
      memberId: member.id,
      value: 'sometime in spring',
    );

    final preview = await repository.previewCustomFieldTypeChange(
      field.id,
      'date',
    );
    expect(preview.values.single.requiresResolution, isTrue);

    await repository.applyCustomFieldTypeChange(
      field.id,
      const CustomFieldDraft(name: 'Anniversary', fieldType: 'date'),
      resolutions: {preview.values.single.valueId: '2026-04-01'},
    );

    expect(
      (await repository.watchCustomFields().first).single.fieldType,
      'date',
    );
    expect(
      (await repository.watchCustomFieldValues(fieldId: field.id).first)
          .single
          .value,
      '2026-04-01',
    );
  });

  test('applies explicit custom-field resolutions atomically and preserves raw values', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Juniper'));
    final members = await repository.watchMembers().first;
    await repository.saveCustomField(
      const CustomFieldDraft(name: 'Rating', fieldType: 'text'),
    );
    final field = (await repository.watchCustomFields().first).single;
    await repository.setCustomFieldValue(
      fieldId: field.id,
      memberId: members[0].id,
      value: '42',
    );
    await repository.setCustomFieldValue(
      fieldId: field.id,
      memberId: members[1].id,
      value: 'not numeric',
    );

    final preview = await repository.previewCustomFieldTypeChange(
      field.id,
      'number',
    );
    expect(preview.canApply, isFalse);
    expect(preview.values, hasLength(2));
    expect(preview.values.every((value) => value.requiresResolution), isTrue);

    await expectLater(
      repository.applyCustomFieldTypeChange(
        field.id,
        const CustomFieldDraft(name: 'Rating', fieldType: 'number'),
        resolutions: {
          preview.values[0].valueId: 42,
          preview.values[1].valueId: 'not a number',
        },
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      (await repository.watchCustomFields().first).single.fieldType,
      'text',
    );
    expect(
      await database.select(database.customFieldValueMigrationProvenance).get(),
      isEmpty,
    );
    expect(
      (await repository.watchCustomFieldValues(fieldId: field.id).first).map(
        (value) => value.value,
      ),
      containsAll(['42', 'not numeric']),
    );

    await repository.applyCustomFieldTypeChange(
      field.id,
      const CustomFieldDraft(name: 'Rating', fieldType: 'number'),
      resolutions: {
        preview.values[0].valueId: 42,
        preview.values[1].valueId: 7,
      },
    );
    expect(
      (await repository.watchCustomFields().first).single.fieldType,
      'number',
    );
    expect(
      (await repository.watchCustomFieldValues(fieldId: field.id).first).map(
        (value) => value.value,
      ),
      containsAll([42, 7]),
    );
    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    expect(
      archive['custom_field_value_migration_provenance'],
      containsAll([
        allOf(
          containsPair('source_type', 'text'),
          containsPair('source_value', '42'),
        ),
        allOf(
          containsPair('source_type', 'text'),
          containsPair('source_value', 'not numeric'),
        ),
      ]),
    );

    final restoredDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(restoredDatabase.close);
    final restored = testRepository(restoredDatabase);
    await restored.ensureLocalSystem();
    await restored.importLocalArchiveJson(jsonEncode(archive));
    final restoredArchive = jsonDecode(
      await restored.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    expect(
      restoredArchive['custom_field_value_migration_provenance'],
      archive['custom_field_value_migration_provenance'],
    );
    final restoredField = (await restored.watchCustomFields().first).single;
    await restored.deleteCustomField(restoredField.id);
    expect(
      await restoredDatabase
          .select(restoredDatabase.customFieldValueMigrationProvenance)
          .get(),
      isEmpty,
    );
  });

  test(
    'rolls back a custom-field type migration after a provenance write fails',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveCustomField(
        const CustomFieldDraft(name: 'Biography', fieldType: 'text'),
      );
      final field = (await repository.watchCustomFields().first).single;
      await repository.setCustomFieldValue(
        fieldId: field.id,
        memberId: null,
        value: 'first source value',
      );
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      await repository.setCustomFieldValue(
        fieldId: field.id,
        memberId: member.id,
        value: 'second source value',
      );
      await database.customStatement('''
      CREATE TRIGGER reject_second_custom_field_provenance
      BEFORE INSERT ON custom_field_value_migration_provenance
      WHEN (SELECT COUNT(*) FROM custom_field_value_migration_provenance) > 0
      BEGIN
        SELECT RAISE(ABORT, 'test provenance failure');
      END
    ''');

      await expectLater(
        repository.updateCustomField(
          field.id,
          const CustomFieldDraft(name: 'Biography', fieldType: 'markdown'),
        ),
        throwsA(anything),
      );

      expect(
        (await repository.watchCustomFields().first).single.fieldType,
        'text',
      );
      expect(
        (await repository.watchCustomFieldValues(fieldId: field.id).first).map(
          (value) => value.value,
        ),
        containsAll(['first source value', 'second source value']),
      );
      expect(
        await database
            .select(database.customFieldValueMigrationProvenance)
            .get(),
        isEmpty,
      );
    },
  );

  test(
    'rejects oversized custom field configuration without altering data',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      await expectLater(
        repository.importLocalArchiveJson(
          jsonEncode({
            'format': 'pluris_haven.local_archive',
            'version': 1,
            'custom_fields': [
              {
                'id': 'field-1',
                'name': 'Oversized choices',
                'configuration': {'choices': List.filled(5001, 'x')},
              },
            ],
          }),
        ),
        throwsArgumentError,
      );

      expect(await repository.watchCustomFields().first, isEmpty);
      await expectLater(
        repository.saveCustomField(
          CustomFieldDraft(
            name: 'Oversized',
            fieldType: 'select',
            configuration: {'choices': List.filled(5001, 'x')},
          ),
        ),
        throwsArgumentError,
      );
      expect(await repository.watchCustomFields().first, isEmpty);
    },
  );

  test('assigns distinct ordering ranks to new members', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LocalHavenRepository(
      database,
      crypto: HavenCrypto(await generateMasterKey()),
    );
    await repository.ensureLocalSystem();

    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Juniper'));

    final members = await repository.watchMembers().first;
    expect(members.map((member) => member.lexoRank).toSet(), hasLength(2));
    expect(
      members.map((member) => member.displayName),
      orderedEquals(['River', 'Juniper']),
    );
  });

  test('member order and ranks survive archive recovery', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final source = testRepository(database);
    await source.ensureLocalSystem();
    await source.saveMember(const MemberDraft(displayName: 'River'));
    await source.saveMember(const MemberDraft(displayName: 'Juniper'));
    await source.saveMember(const MemberDraft(displayName: 'Kai'));
    final beforeReorder = await source.watchMembers().first;
    await source.reorderMember(
      beforeReorder.last.id,
      null,
      beforeReorder.first.lexoRank,
    );
    final expected = await source.watchMembers().first;
    expect(expected.map((member) => member.displayName), [
      'Kai',
      'River',
      'Juniper',
    ]);

    final archive = await source.buildLocalArchiveJson();
    final records =
        (jsonDecode(archive) as Map<String, dynamic>)['members'] as List;
    expect(
      {for (final record in records) record['id']: record['lexo_rank']},
      {for (final member in expected) member.id: member.lexoRank},
    );

    final restoredDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(restoredDatabase.close);
    final restored = testRepository(restoredDatabase);
    await restored.ensureLocalSystem();
    await restored.importLocalArchiveJson(archive);
    final actual = await restored.watchMembers().first;
    expect(
      actual.map((member) => member.id),
      expected.map((member) => member.id),
    );
    expect(
      actual.map((member) => member.lexoRank),
      expected.map((member) => member.lexoRank),
    );
  });

  test('rejects invisible and directional controls in member names', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    final member = (await repository.watchMembers().first).single;

    for (final disguisedName in ['Ka\u200Bi', 'ev\u202Eil']) {
      expect(
        repository.saveMember(MemberDraft(displayName: disguisedName)),
        throwsFormatException,
      );
      expect(
        repository.updateMember(
          member.id,
          MemberDraft(displayName: disguisedName),
        ),
        throwsFormatException,
      );
    }
    expect((await repository.watchMembers().first).single.displayName, 'Kai');
    expect(memberNameComparisonKey('Ka\u200Bi'), 'kai');
    expect(memberNameComparisonKey(' Kai  '), 'kai');
  });

  test('reuses member decryptions when only metadata changes', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = _CountingHavenCrypto();
    final repository = LocalHavenRepository(database, crypto: crypto);
    await repository.ensureLocalSystem();
    await repository.saveMember(
      const MemberDraft(
        displayName: 'River',
        pronouns: 'they/them',
        colorHex: '#123456',
        birthday: '02-03',
        emoji: 'R',
        privacy: 'trusted',
        description: 'Profile',
        avatarUrl: 'local-avatar:river.png',
        pluralKitId: 'pk-river',
      ),
    );

    final members = StreamIterator(
      repository.watchMembers(includeArchived: true),
    );
    addTearDown(members.cancel);
    expect(await members.moveNext(), isTrue);
    final memberId = members.current.single.id;
    expect(crypto.decryptCalls, 9);

    await repository.archiveMember(memberId);
    expect(await members.moveNext(), isTrue);
    expect(members.current.single.archived, isTrue);
    expect(crypto.decryptCalls, 9);

    await repository.updateMember(
      memberId,
      const MemberDraft(
        displayName: 'Brook',
        pronouns: 'they/them',
        colorHex: '#654321',
        birthday: '02-03',
        emoji: 'B',
        privacy: 'trusted',
        description: 'Updated profile',
        avatarUrl: 'local-avatar:brook.png',
        pluralKitId: 'pk-brook',
      ),
    );
    expect(await members.moveNext(), isTrue);
    expect(members.current.single.displayName, 'Brook');
    expect(crypto.decryptCalls, 18);
  });

  test('member list projections decrypt only visible fields', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = _CountingHavenCrypto();
    final repository = LocalHavenRepository(database, crypto: crypto);
    await repository.ensureLocalSystem();
    await repository.saveMember(
      const MemberDraft(
        displayName: 'River',
        pronouns: 'they/them',
        colorHex: '#123456',
        birthday: '02-03',
        emoji: 'R',
        privacy: 'trusted',
        description: 'Profile',
        avatarUrl: 'local-avatar:river.png',
        pluralKitId: 'pk-river',
      ),
    );

    final member = (await repository.watchMembers(listOnly: true).first).single;

    expect(crypto.decryptCalls, 5);
    expect(member.displayName, 'River');
    expect(member.pronouns, 'they/them');
    expect(member.description, isNull);
    expect(member.pluralKitId, isNull);
  });

  test('filters archived members and custom fronts independently', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LocalHavenRepository(
      database,
      crypto: HavenCrypto(SecretKey(List<int>.generate(32, (index) => index))),
    );
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Co-fronting'));

    final savedMembers = await repository.watchMembers().first;
    final normalMember = savedMembers.singleWhere(
      (member) => member.displayName == 'River',
    );
    final customFront = savedMembers.singleWhere(
      (member) => member.displayName == 'Co-fronting',
    );
    await (database.update(database.members)
          ..where((member) => member.id.equals(customFront.id)))
        .write(const MembersCompanion(isCustomFront: Value(true)));
    await repository.archiveMember(normalMember.id);

    expect(await repository.watchMembers().first, isEmpty);
    expect(
      await repository.watchMembers(includeArchived: true).first,
      hasLength(1),
    );
    expect(
      await repository.watchMembers(includeCustomFronts: true).first,
      hasLength(1),
    );
    expect(
      await repository
          .watchMembers(includeArchived: true, includeCustomFronts: true)
          .first,
      hasLength(2),
    );
  });

  test('stores and clears current front in the local database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    var snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.systemName, 'Local system');
    expect(snapshot.currentFrontText, 'None');
    expect(snapshot.frontHistoryCount, 0);

    await repository.setCustomFront('blurry co-con');
    snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.currentFrontText, 'blurry co-con');
    expect(snapshot.currentFrontStatus, 'fronting');
    expect(snapshot.frontHistoryCount, 1);

    var history = await repository.watchFrontHistory().first;
    expect(history, hasLength(1));
    expect(history.single.label, 'blurry co-con');
    expect(history.single.isActive, isTrue);

    await repository.clearCurrentFront();
    snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.currentFrontText, 'None');
    expect(snapshot.currentFrontStatus, 'none');
    expect(snapshot.frontHistoryCount, 1);

    history = await repository.watchFrontHistory().first;
    expect(history.single.isActive, isFalse);
  });

  test('adds fronts without replacing the current front', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));
    final members = await repository.watchMembers().first;
    final iris = members.singleWhere((member) => member.displayName == 'Iris');
    final sage = members.singleWhere((member) => member.displayName == 'Sage');

    await repository.setFrontMembers([iris.id]);
    expect((await repository.loadHomeSnapshot()).currentFrontText, 'Iris');

    await repository.addFrontMembers([sage.id]);
    expect(
      (await repository.loadHomeSnapshot()).currentFrontText,
      'Iris, Sage',
    );

    await repository.setCustomFront('Away');
    await repository.addCustomFront('Asleep');
    await repository.addFrontMembers([iris.id]);
    expect(
      (await repository.loadHomeSnapshot()).currentFrontText,
      'Away, Asleep, Iris',
    );

    await repository.setFrontMembers([sage.id]);
    expect(
      (await repository.loadHomeSnapshot()).currentFrontText,
      'Away, Asleep, Sage',
    );
  });

  test('creates and edits historical front intervals', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    final member = (await repository.watchMembers().first).single;
    final started = DateTime.utc(2026, 1, 1, 10);
    final ended = DateTime.utc(2026, 1, 1, 11);

    await repository.saveFrontHistoryEntry(
      FrontHistoryDraft(
        startedAt: started,
        endedAt: ended,
        memberIds: [member.id],
        statusNote: 'Morning',
      ),
    );
    var history = await repository.watchFrontHistory().first;
    expect(history.single.label, 'River');
    expect(history.single.memberIds, [member.id]);
    expect(history.single.endedAt?.toUtc(), ended);

    await repository.updateFrontHistoryEntry(
      history.single.id,
      FrontHistoryDraft(
        startedAt: started,
        endedAt: ended.add(const Duration(hours: 1)),
        label: 'Blurry',
      ),
    );
    history = await repository.watchFrontHistory().first;
    expect(history.single.label, 'Blurry');
    expect(history.single.memberIds, isEmpty);
    expect(history.single.endedAt?.toUtc(), DateTime.utc(2026, 1, 1, 12));
    final audit = await repository
        .watchFrontAuditEvents(history.single.id)
        .first;
    expect(audit, hasLength(1));
    expect(audit.single.beforeSnapshot, contains('Morning'));
    expect(audit.single.afterSnapshot, contains('Blurry'));
  });

  test('replacing selected members preserves overlapping active intervals and custom fronts', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    for (final name in ['Iris', 'Sage', 'River']) {
      await repository.saveMember(MemberDraft(displayName: name));
    }
    final members = await repository.watchMembers().first;
    final ids = {for (final member in members) member.displayName: member.id};

    await repository.setFrontMembers([ids['Iris']!, ids['Sage']!]);
    await repository.addCustomFront('Away');
    final before = await repository.watchFrontHistory().first;
    final iris = before.singleWhere(
      (entry) => entry.memberIds.contains(ids['Iris']),
    );
    final sage = before.singleWhere(
      (entry) => entry.memberIds.contains(ids['Sage']),
    );
    final custom = before.singleWhere((entry) => entry.label == 'Away');

    await repository.setFrontMembers([ids['Iris']!, ids['River']!]);
    await repository.setFrontMembers([ids['Iris']!, ids['River']!]);
    final after = await repository.watchFrontHistory().first;
    expect(after.singleWhere((entry) => entry.id == iris.id).isActive, isTrue);
    expect(
      after.singleWhere((entry) => entry.id == iris.id).startedAt,
      iris.startedAt,
    );
    expect(after.singleWhere((entry) => entry.id == sage.id).isActive, isFalse);
    expect(
      after.singleWhere((entry) => entry.id == custom.id).isActive,
      isTrue,
    );
    expect(
      after.where((entry) => entry.memberIds.contains(ids['River'])),
      hasLength(1),
    );
    expect(after, hasLength(4));

    await repository.setFrontMembers(const []);
    final clearedMembers = await repository.watchFrontHistory().first;
    expect(
      clearedMembers.where(
        (entry) => entry.memberIds.isNotEmpty && entry.isActive,
      ),
      isEmpty,
    );
    expect(
      clearedMembers.singleWhere((entry) => entry.id == custom.id).isActive,
      isTrue,
    );
  });

  test(
    'deleted custom shortcut leaves an active front reachable to end',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      await repository.setFrontMembers([member.id]);
      await repository.addCustomFront('Away');
      final before = await repository.watchFrontHistory().first;
      final memberFront = before.singleWhere(
        (entry) => entry.memberIds.contains(member.id),
      );
      final customFront = before.singleWhere((entry) => entry.label == 'Away');
      final now = DateTime.now().toUtc();
      await repository.saveNamedFront(
        NamedFront(
          id: 'saved-away',
          systemId: localSystemId,
          name: 'Away',
          customLabel: 'Away',
          createdAt: now,
          updatedAt: now,
        ),
        const [],
      );

      await repository.deleteNamedFront('saved-away');
      expect(await repository.watchNamedFronts().first, isEmpty);
      expect(
        (await repository.watchFrontHistory().first)
            .singleWhere((entry) => entry.id == customFront.id)
            .isActive,
        isTrue,
      );
      await expectLater(
        repository.endCustomFrontSession(memberFront.id),
        throwsFormatException,
      );

      await repository.endCustomFrontSession(customFront.id);
      await repository.endCustomFrontSession(customFront.id);
      final after = await repository.watchFrontHistory().first;
      expect(
        after.singleWhere((entry) => entry.id == customFront.id).isActive,
        isFalse,
      );
      expect(
        after.singleWhere((entry) => entry.id == customFront.id).label,
        'Away',
      );
      expect(
        after.singleWhere((entry) => entry.id == memberFront.id).isActive,
        isTrue,
      );
      expect((await repository.loadHomeSnapshot()).currentFrontText, 'River');
      expect(
        await repository.watchFrontAuditEvents(customFront.id).first,
        hasLength(1),
      );
    },
  );

  test(
    'editing an active front keeps its end unset until explicitly supplied',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      await repository.setFrontMembers([member.id]);
      final active = (await repository.watchFrontHistory().first).single;

      await repository.updateFrontHistoryEntry(
        active.id,
        FrontHistoryDraft(
          startedAt: active.startedAt,
          endedAt: null,
          memberIds: active.memberIds,
          statusNote: 'Updated note',
        ),
      );
      final updated = (await repository.watchFrontHistory().first).single;
      expect(updated.isActive, isTrue);
      expect(updated.startedAt, active.startedAt);
      expect(updated.statusNote, 'Updated note');

      final end = DateTime.now().toUtc();
      await repository.updateFrontHistoryEntry(
        active.id,
        FrontHistoryDraft(
          startedAt: active.startedAt,
          endedAt: end,
          memberIds: active.memberIds,
          statusNote: 'Updated note',
        ),
      );
      expect(
        (await repository.watchFrontHistory().first).single.isActive,
        isFalse,
      );
    },
  );

  test(
    'replacing part of an imported grouped front preserves the retained start',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'Iris'));
      await repository.saveMember(const MemberDraft(displayName: 'Sage'));
      final members = await repository.watchMembers().first;
      final iris = members.singleWhere(
        (member) => member.displayName == 'Iris',
      );
      final sage = members.singleWhere(
        (member) => member.displayName == 'Sage',
      );
      final started = DateTime.utc(2026, 1, 1, 10);
      await database
          .into(database.frontSessions)
          .insert(
            FrontSessionsCompanion.insert(
              id: 'grouped-front',
              systemId: localSystemId,
              startedAt: started,
              createdAt: started,
              updatedAt: started,
            ),
          );
      for (final member in [iris, sage]) {
        await database
            .into(database.frontSessionMembers)
            .insert(
              FrontSessionMembersCompanion.insert(
                sessionId: 'grouped-front',
                memberId: member.id,
              ),
            );
      }
      final originalStart =
          (await repository.watchFrontHistory().first).single.startedAt;

      await repository.setFrontMembers([iris.id]);
      final history = await repository.watchFrontHistory().first;
      expect(history, hasLength(2));
      final retained = history.singleWhere(
        (entry) => entry.id == 'grouped-front',
      );
      expect(retained.isActive, isTrue);
      expect(retained.memberIds, [iris.id]);
      expect(retained.startedAt, originalStart);
      final removed = history.singleWhere(
        (entry) => entry.id != 'grouped-front',
      );
      expect(removed.isActive, isFalse);
      expect(removed.memberIds, [sage.id]);
      expect(removed.startedAt, originalStart);
    },
  );

  test(
    'rolls back a front mutation when its required audit insert fails',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      final started = DateTime.utc(2026, 1, 1, 10);
      await repository.saveFrontHistoryEntry(
        FrontHistoryDraft(
          startedAt: started,
          endedAt: started.add(const Duration(hours: 1)),
          label: 'Original label',
          statusNote: 'Original status',
        ),
      );
      final front = (await repository.watchFrontHistory().first).single;
      await database.customStatement('''
CREATE TRIGGER reject_front_audit_insert
BEFORE INSERT ON front_audit_events
BEGIN
  SELECT RAISE(ABORT, 'injected front audit failure');
END;
''');

      await expectLater(
        repository.updateFrontStatusNote(front.id, 'Changed status'),
        throwsA(anything),
      );
      final unchanged = (await repository.watchFrontHistory().first).single;
      expect(unchanged.statusNote, 'Original status');
      expect(await repository.watchFrontAuditEvents(front.id).first, isEmpty);
    },
  );

  test(
    'deleting an edited front detaches but preserves its audit history',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      final started = DateTime.utc(2026, 1, 1, 10);
      await repository.saveFrontHistoryEntry(
        FrontHistoryDraft(
          startedAt: started,
          endedAt: started.add(const Duration(hours: 1)),
          memberIds: [member.id],
          label: 'Edited',
        ),
      );
      final front = (await repository.watchFrontHistory().first).single;
      await repository.updateFrontHistoryEntry(
        front.id,
        FrontHistoryDraft(
          startedAt: started,
          endedAt: started.add(const Duration(hours: 2)),
          memberIds: [member.id],
        ),
      );

      await repository.deleteFrontSession(front.id);

      final stored = await database.select(database.frontAuditEvents).get();
      expect(stored, hasLength(1));
      expect(stored.single.frontId, isNull);
      expect(stored.single.historicalFrontId, front.id);
    },
  );

  test('stores app customization in the local database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    var customization = await repository.loadCustomization();
    expect(customization.themeMode, HavenThemeMode.dark);
    expect(customization.navigationLayout, HavenNavigationLayout.automatic);
    expect(customization.fontFamily, HavenFontFamily.system);
    expect(customization.accentColor, HavenAccentColor.purple);
    expect(customization.compactDashboard, isFalse);
    expect(customization.showDashboardSubtitles, isTrue);
    expect(customization.dashboardShortcutIds, defaultDashboardShortcutIds);
    expect(
      customization.bottomNavigationShortcutIds,
      defaultBottomNavigationShortcutIds,
    );
    expect(customization.languageCode, 'system');

    await repository.setThemeMode(HavenThemeMode.system);
    await repository.setNavigationLayout(HavenNavigationLayout.bottom);
    await repository.setFontFamily(HavenFontFamily.serif);
    await repository.setAccentColor(HavenAccentColor.teal);
    await repository.setCompactDashboard(true);
    await repository.setShowDashboardSubtitles(false);
    await repository.setDashboardShortcutVisible('analytics', true);
    await repository.moveDashboardShortcut('analytics', -10);
    await repository.setDashboardShortcutVisible('notes', false);
    await repository.setLanguageCode('pt-BR');
    await repository.setBottomNavigationShortcutIds(const [
      'notes',
      'groups',
      'analytics',
      'chat',
    ]);

    customization = await repository.loadCustomization();
    expect(customization.themeMode, HavenThemeMode.system);
    expect(customization.navigationLayout, HavenNavigationLayout.bottom);
    expect(customization.fontFamily, HavenFontFamily.serif);
    expect(customization.accentColor, HavenAccentColor.teal);
    expect(customization.compactDashboard, isTrue);
    expect(customization.showDashboardSubtitles, isFalse);
    expect(customization.dashboardShortcutIds.first, 'analytics');
    expect(customization.dashboardShortcutIds, isNot(contains('notes')));
    expect(customization.bottomNavigationShortcutIds, const [
      'notes',
      'groups',
      'analytics',
    ]);
    expect(customization.languageCode, 'pt-BR');
    expect(customization.language.label, 'português brasileiro');

    await repository.resetDashboardShortcuts();
    customization = await repository.loadCustomization();
    expect(customization.dashboardShortcutIds, defaultDashboardShortcutIds);

    await repository.setDashboardShortcutIds(const []);
    customization = await repository.loadCustomization();
    expect(customization.dashboardShortcutIds, isEmpty);
  });

  test(
    'dashboard shortcuts keep their positions when hidden and shown',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      final original = await repository.loadCustomization();
      final originalOrder = original.dashboardShortcutOrderIds;
      final originalVisible = original.dashboardShortcutIds;

      await repository.setDashboardShortcutVisible('notes', false);
      var customization = await repository.loadCustomization();
      expect(customization.dashboardShortcutIds, isNot(contains('notes')));
      expect(customization.dashboardShortcutOrderIds, originalOrder);

      await repository.setDashboardShortcutVisible('notes', true);
      customization = await repository.loadCustomization();
      expect(customization.dashboardShortcutIds, originalVisible);
      expect(customization.dashboardShortcutOrderIds, originalOrder);

      await repository.moveDashboardShortcut('groups', 1);
      final moved = await repository.loadCustomization();
      expect(
        moved.dashboardShortcutIds.indexOf('groups'),
        originalVisible.indexOf('groups') + 1,
      );
      await repository.setDashboardShortcutVisible('groups', false);
      await repository.setDashboardShortcutVisible('groups', true);
      customization = await repository.loadCustomization();
      expect(customization.dashboardShortcutIds, moved.dashboardShortcutIds);
      expect(
        customization.dashboardShortcutOrderIds,
        moved.dashboardShortcutOrderIds,
      );

      await repository.resetDashboardShortcuts();
      customization = await repository.loadCustomization();
      expect(customization.dashboardShortcutIds, defaultDashboardShortcutIds);
      expect(customization.dashboardShortcutOrderIds, originalOrder);
    },
  );

  test('migrates plaintext member names to encrypted storage', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = HavenCrypto(await generateMasterKey());
    final encryptedRepository = LocalHavenRepository(database, crypto: crypto);
    await encryptedRepository.ensureLocalSystem();
    final now = DateTime.now().toUtc();
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            id: 'legacy-member',
            systemId: localSystemId,
            displayName: 'River',
            pronouns: const Value('they/them'),
            colorHex: const Value('#123456'),
            birthday: const Value('02-03'),
            emoji: const Value('🌊'),
            privacy: const Value('trusted'),
            description: const Value('Legacy private profile'),
            avatarUrl: const Value('local-avatar:river.png'),
            pluralKitId: const Value('pk-river'),
            lexoRank: '0|zzzzzz',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await encryptedRepository.migrateMemberNamesToEncryption();
    final changesAfterMigration = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();
    await encryptedRepository.migrateMemberNamesToEncryption();
    final changesAfterNoOp = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();

    final stored = (await database.select(database.members).get()).single;
    expect(stored.displayName, isNot('River'));
    expect(stored.pronouns, isNot('they/them'));
    expect(stored.description, isNot('Legacy private profile'));
    expect(stored.profileEncryptionVersion, 2);
    expect(stored.displayNameHash, isNotEmpty);
    expect(
      changesAfterNoOp.read<int>('count'),
      changesAfterMigration.read<int>('count'),
    );
    expect(
      await (database.select(database.appPreferences)..where(
            (row) => row.key.equals('internal.member_encryption_sweep_version'),
          ))
          .getSingle()
          .then((row) => row.value),
      '2',
    );
    final member = (await encryptedRepository.watchMembers().first).single;
    expect(member.displayName, 'River');
    expect(member.pronouns, 'they/them');
    expect(member.description, 'Legacy private profile');
  });

  test('migrates unauthenticated empty protected text', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = HavenCrypto(await generateMasterKey());
    final repository = LocalHavenRepository(database, crypto: crypto);
    await repository.ensureLocalSystem();
    final now = DateTime.now().toUtc();
    await (database.update(database.pluralSystems)
          ..where((row) => row.id.equals(localSystemId)))
        .write(const PluralSystemsCompanion(name: Value('ph2:')));
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            id: 'member-empty',
            systemId: localSystemId,
            displayName: (await crypto.encrypt(
              'River',
              aad: 'members:member-empty:display_name',
            ))!,
            displayNameHash: Value(await crypto.blindIndex('River')),
            profileEncryptionVersion: const Value(2),
            pronouns: const Value(''),
            lexoRank: '0|zzzzzz',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            id: 'member-partial-migration',
            systemId: localSystemId,
            displayName: (await crypto.encrypt(
              'Mica',
              aad: 'members:member-partial-migration:display_name',
            ))!,
            displayNameHash: Value(await crypto.blindIndex('Mica')),
            profileEncryptionVersion: const Value(1),
            pronouns: const Value(''),
            lexoRank: '0|zzzzzz1',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await repository.migrateUnauthenticatedEmptyCiphertexts();
    await repository.migrateMemberNamesToEncryption();

    final system = await database.select(database.pluralSystems).getSingle();
    final members = await database.select(database.members).get();
    final member = members.singleWhere((row) => row.id == 'member-empty');
    final partiallyMigrated = members.singleWhere(
      (row) => row.id == 'member-partial-migration',
    );
    expect(system.name, startsWith('ph2:v2:'));
    expect(member.pronouns, startsWith('v2:'));
    expect(partiallyMigrated.pronouns, startsWith('v2:'));
    expect(partiallyMigrated.profileEncryptionVersion, 2);
    expect((await repository.loadHomeSnapshot()).systemName, '');
    final summaries = await repository.watchMembers().first;
    expect(
      summaries.singleWhere((row) => row.id == 'member-empty').pronouns,
      '',
    );
    expect(
      summaries
          .singleWhere((row) => row.id == 'member-partial-migration')
          .displayName,
      'Mica',
    );
    expect(
      await (database.select(database.appPreferences)..where(
            (row) => row.key.equals('internal.empty_ciphertext_sweep_version'),
          ))
          .getSingle()
          .then((row) => row.value),
      '1',
    );
  });

  test('migrates legacy ph1 local text to context-bound ph2', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final masterKey = await generateMasterKey();
    final repository = LocalHavenRepository(
      database,
      crypto: HavenCrypto(masterKey),
    );
    await repository.ensureLocalSystem();
    await repository.saveNote(
      const NoteDraft(title: 'Current title', body: 'Current body'),
    );
    final note = (await database.select(database.notes).get()).single;
    await (database.update(
      database.notes,
    )..where((row) => row.id.equals(note.id))).write(
      NotesCompanion(
        title: Value(await _legacyLocalText(masterKey, 'Legacy title')),
        body: Value(await _legacyLocalText(masterKey, 'Legacy body')),
      ),
    );

    await repository.migrateLegacyLocalTextToAad();
    final migrated = (await database.select(database.notes).get()).single;

    expect(migrated.title, startsWith('ph2:v2:'));
    expect(migrated.body, startsWith('ph2:v2:'));
    expect((await repository.watchNotes().first).single.title, 'Legacy title');
    expect((await repository.watchNotes().first).single.body, 'Legacy body');

    final changesAfterMigration = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();
    await repository.migrateLegacyLocalTextToAad();
    final changesAfterNoOp = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();
    expect(
      changesAfterNoOp.read<int>('count'),
      changesAfterMigration.read<int>('count'),
    );
  });

  test('reindexes existing member names with Unicode normalization', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final crypto = HavenCrypto(await generateMasterKey());
    final repository = LocalHavenRepository(database, crypto: crypto);
    await repository.ensureLocalSystem();
    final now = DateTime.now().toUtc();
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            id: 'member-unicode',
            systemId: localSystemId,
            displayName: (await crypto.encrypt(
              'Cafe\u0301',
              aad: 'members:member-unicode:display_name',
            ))!,
            displayNameHash: const Value('legacy-normalization-hash'),
            profileEncryptionVersion: const Value(2),
            lexoRank: '0|zzzzzz',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await repository.migrateBlindIndexesToUnicodeNormalization();
    final migrated = (await database.select(database.members).get()).single;
    expect(migrated.displayNameHash, await crypto.blindIndex('Caf\u00e9'));

    final changesAfterMigration = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();
    await repository.migrateBlindIndexesToUnicodeNormalization();
    final changesAfterNoOp = await database
        .customSelect('SELECT total_changes() AS count')
        .getSingle();
    expect(
      changesAfterNoOp.read<int>('count'),
      changesAfterMigration.read<int>('count'),
    );
  });

  test('stores members and links them to front sessions', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.saveMember(
      const MemberDraft(
        displayName: 'Iris',
        pronouns: 'she/they',
        birthday: '02-03',
        emoji: 'I',
        privacy: 'trusted',
      ),
    );

    var members = await repository.watchMembers().first;
    expect(members, hasLength(1));
    expect(members.single.displayName, 'Iris');
    expect(members.single.pronouns, 'she/they');
    expect(members.single.birthday, '02-03');
    expect(members.single.emoji, 'I');
    expect(members.single.privacy, 'trusted');

    var snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.memberCount, 1);

    await repository.setFrontMembers([members.single.id]);
    snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.currentFrontText, 'Iris');
    expect(snapshot.frontHistoryCount, 1);

    final history = await repository.watchFrontHistory().first;
    expect(history.single.label, 'Iris');

    final frontLinks = await database
        .select(database.frontSessionMembers)
        .get();
    expect(frontLinks, hasLength(1));
    expect(frontLinks.single.memberId, members.single.id);

    await repository.archiveMember(members.single.id);
    members = await repository.watchMembers().first;
    expect(members, isEmpty);

    snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.memberCount, 0);
  });

  test(
    'tombstones a member without breaking dependent local history',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      final now = DateTime.utc(2026, 9, 14);
      final system =
          (await database.select(database.pluralSystems).get()).single;
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      Future<String> encrypt(
        String value,
        String table,
        String rowId,
        String column,
      ) => _encryptedLocalText(testCrypto(), value, table, rowId, column);

      await database
          .into(database.systemGroups)
          .insert(
            SystemGroupsCompanion.insert(
              id: 'group-1',
              systemId: system.id,
              name: await encrypt('group', 'system_groups', 'group-1', 'name'),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.groupMembers)
          .insert(
            GroupMembersCompanion.insert(
              groupId: 'group-1',
              memberId: member.id,
            ),
          );
      await database
          .into(database.tags)
          .insert(
            TagsCompanion.insert(
              id: 'tag-1',
              systemId: system.id,
              name: await encrypt('tag', 'tags', 'tag-1', 'name'),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.memberTags)
          .insert(
            MemberTagsCompanion.insert(tagId: 'tag-1', memberId: member.id),
          );
      await database
          .into(database.frontSessions)
          .insert(
            FrontSessionsCompanion.insert(
              id: 'front-1',
              systemId: system.id,
              startedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.frontSessionMembers)
          .insert(
            FrontSessionMembersCompanion.insert(
              sessionId: 'front-1',
              memberId: member.id,
            ),
          );
      await database
          .into(database.notes)
          .insert(
            NotesCompanion.insert(
              id: 'note-1',
              systemId: system.id,
              memberId: Value(member.id),
              title: await encrypt('note', 'notes', 'note-1', 'title'),
              body: await encrypt('body', 'notes', 'note-1', 'body'),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.messages)
          .insert(
            MessagesCompanion.insert(
              id: 'message-1',
              systemId: system.id,
              memberId: Value(member.id),
              boardMemberId: Value(member.id),
              body: await encrypt('body', 'messages', 'message-1', 'body'),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.reminders)
          .insert(
            RemindersCompanion.insert(
              id: 'reminder-1',
              systemId: system.id,
              title: await encrypt('title', 'reminders', 'reminder-1', 'title'),
              scheduleText: await encrypt(
                'daily',
                'reminders',
                'reminder-1',
                'schedule_text',
              ),
              triggerMemberId: Value(member.id),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.customFieldDefinitions)
          .insert(
            CustomFieldDefinitionsCompanion.insert(
              id: 'field-1',
              systemId: system.id,
              name: await encrypt(
                'field',
                'custom_field_definitions',
                'field-1',
                'name',
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.customFieldValues)
          .insert(
            CustomFieldValuesCompanion.insert(
              id: 'value-1',
              fieldId: 'field-1',
              memberId: Value(member.id),
              value: await encrypt(
                'value',
                'custom_field_values',
                'value-1',
                'value',
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'journal-1',
              systemId: system.id,
              memberId: Value(member.id),
              body: await encrypt(
                'body',
                'journal_entries',
                'journal-1',
                'body',
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.namedFronts)
          .insert(
            NamedFrontsCompanion.insert(
              id: 'named-front-1',
              systemId: system.id,
              name: await encrypt(
                'template',
                'named_fronts',
                'named-front-1',
                'name',
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.namedFrontMembers)
          .insert(
            NamedFrontMembersCompanion.insert(
              namedFrontId: 'named-front-1',
              memberId: member.id,
            ),
          );
      await database
          .into(database.privacyBuckets)
          .insert(
            PrivacyBucketsCompanion.insert(
              id: 'privacy-1',
              systemId: system.id,
              name: await encrypt(
                'privacy',
                'privacy_buckets',
                'privacy-1',
                'name',
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await database
          .into(database.privacyBucketMembers)
          .insert(
            PrivacyBucketMembersCompanion.insert(
              bucketId: 'privacy-1',
              memberId: member.id,
            ),
          );

      final impact = await repository.previewMemberDeletion(member.id);
      expect(impact.groupLinks, 1);
      expect(impact.tagLinks, 1);
      expect(impact.namedFrontLinks, 1);
      expect(impact.privacyBucketLinks, 1);
      expect(impact.customFieldValues, 1);
      expect(impact.activeFrontSessions, 1);
      expect(impact.frontHistoryLinks, 1);
      expect(impact.notes, 1);
      expect(impact.messages, 1);
      expect(impact.journals, 1);
      expect(impact.reminderTriggers, 1);

      await repository.deleteMember(member.id);

      expect(await repository.watchMembers().first, isEmpty);
      expect(
        await repository.watchMembers(includeArchived: true).first,
        isEmpty,
      );
      expect(await repository.watchDeletedMembers().first, hasLength(1));
      final storedMember = await (database.select(
        database.members,
      )..where((row) => row.id.equals(member.id))).getSingle();
      expect(storedMember.deletedAt, isNotNull);
      await expectLater(
        repository.setFrontMembers([member.id]),
        throwsA(isA<FormatException>()),
      );
      expect(await database.select(database.groupMembers).get(), hasLength(1));
      expect(await database.select(database.memberTags).get(), hasLength(1));
      expect(
        await database.select(database.frontSessionMembers).get(),
        hasLength(1),
      );
      final front = await database.select(database.frontSessions).getSingle();
      expect(front.endedAt, isNotNull);
      final history = await repository.watchFrontHistory().first;
      expect(history.single.memberIds, [member.id]);
      expect(history.single.label, 'River');
      expect(await database.select(database.notes).get(), hasLength(1));
      expect(await database.select(database.messages).get(), hasLength(1));
      expect(await database.select(database.reminders).get(), hasLength(1));
      expect(
        await database.select(database.customFieldValues).get(),
        hasLength(1),
      );
      expect(
        await database.select(database.journalEntries).get(),
        hasLength(1),
      );
      expect(
        await database.select(database.namedFrontMembers).get(),
        hasLength(1),
      );
      expect(
        await database.select(database.privacyBucketMembers).get(),
        hasLength(1),
      );

      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      final archivedMember =
          (archive['members'] as List).single as Map<String, dynamic>;
      expect(archivedMember['deleted_at'], isNotNull);

      final restoredDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(restoredDatabase.close);
      final restored = testRepository(restoredDatabase);
      await restored.ensureLocalSystem();
      await restored.importLocalArchiveJson(jsonEncode(archive));
      final restoredMember = await (restoredDatabase.select(
        restoredDatabase.members,
      )..where((row) => row.id.equals(member.id))).getSingle();
      expect(restoredMember.deletedAt, isNotNull);
      expect(await restored.watchMembers(includeArchived: true).first, isEmpty);
      expect(await restored.watchDeletedMembers().first, hasLength(1));

      await restored.restoreDeletedMember(member.id);
      expect(await restored.watchMembers().first, hasLength(1));
      await restored.deleteMember(member.id);
      await restored.purgeMember(member.id);
      expect(await restored.watchDeletedMembers().first, isEmpty);
      final purgedMember = await (restoredDatabase.select(
        restoredDatabase.members,
      )..where((row) => row.id.equals(member.id))).getSingle();
      expect(purgedMember.purgedAt, isNotNull);
      expect(purgedMember.description, isNull);
      expect(purgedMember.avatarUrl, isNull);
      expect(
        await restoredDatabase.select(restoredDatabase.customFieldValues).get(),
        isEmpty,
      );
      expect(
        await restoredDatabase.select(restoredDatabase.memberTags).get(),
        isEmpty,
      );
      expect(
        await restoredDatabase.select(restoredDatabase.groupMembers).get(),
        isEmpty,
      );
      final retainedHistory = await restored.watchFrontHistory().first;
      expect(retainedHistory.single.memberIds, [member.id]);
    },
  );

  test('fails closed when a protected member name is corrupted', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'River'));

    final stored = (await database.select(database.members).get()).single;
    await (database.update(
      database.members,
    )..where((member) => member.id.equals(stored.id))).write(
      MembersCompanion(
        displayName: const Value('corrupted ciphertext'),
        displayNameHash: Value(stored.displayNameHash),
      ),
    );

    expect(repository.watchMembers().first, throwsA(anything));
  });

  test(
    'purge removes member migration provenance and rejects stale updates',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      await repository.saveCustomField(
        const CustomFieldDraft(name: 'Biography', fieldType: 'text'),
      );
      final field = (await repository.watchCustomFields().first).single;
      await repository.setCustomFieldValue(
        fieldId: field.id,
        memberId: member.id,
        value: 'private source text',
      );
      await repository.updateCustomField(
        field.id,
        const CustomFieldDraft(name: 'Biography', fieldType: 'markdown'),
      );
      expect(
        await database
            .select(database.customFieldValueMigrationProvenance)
            .get(),
        hasLength(1),
      );

      await repository.deleteMember(member.id);
      await repository.purgeMember(member.id);
      await repository.updateMember(
        member.id,
        const MemberDraft(
          displayName: 'Stale private name',
          description: 'stale',
        ),
      );

      expect(
        await database
            .select(database.customFieldValueMigrationProvenance)
            .get(),
        isEmpty,
      );
      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      expect(archive['custom_field_value_migration_provenance'], isEmpty);
      final tombstone = await (database.select(
        database.members,
      )..where((row) => row.id.equals(member.id))).getSingle();
      expect(tombstone.purgedAt, isNotNull);
      expect(tombstone.description, isNull);
    },
  );

  test('rejects local ciphertext moved between rows or columns', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(const NoteDraft(title: 'One', body: 'First'));
    await repository.saveNote(const NoteDraft(title: 'Two', body: 'Second'));

    final stored = await database.select(database.notes).get();
    expect(stored, hasLength(2));
    await (database.update(database.notes)
          ..where((row) => row.id.equals(stored.first.id)))
        .write(NotesCompanion(title: Value(stored.last.title)));
    expect(repository.buildLocalArchiveJson(), throwsA(anything));

    await (database.update(database.notes)
          ..where((row) => row.id.equals(stored.first.id)))
        .write(NotesCompanion(title: Value(stored.first.body)));
    expect(repository.buildLocalArchiveJson(), throwsA(anything));
  });

  test('restores revision plaintext under the target record context', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(
      const NoteDraft(title: 'Current title', body: 'Current body'),
    );
    final note = (await repository.watchNotes().first).single;
    final now = DateTime.now().toUtc();
    await database
        .into(database.contentRevisions)
        .insert(
          ContentRevisionsCompanion.insert(
            id: 'revision-restore-test',
            targetType: 'note',
            targetId: note.id,
            title: Value(
              await _encryptedLocalText(
                testCrypto(),
                'Earlier title',
                'content_revisions',
                'revision-restore-test',
                'title',
              ),
            ),
            body: await _encryptedLocalText(
              testCrypto(),
              'Earlier body',
              'content_revisions',
              'revision-restore-test',
              'body',
            ),
            createdAt: now,
          ),
        );

    await repository.restoreRevision('revision-restore-test', 'note', note.id);

    final restored = (await repository.watchNotes().first).single;
    expect(restored.title, 'Earlier title');
    expect(restored.body, 'Earlier body');
    final raw = (await database.select(database.notes).get()).single;
    expect(raw.title, startsWith('ph2:'));
    expect(raw.body, startsWith('ph2:'));
  });

  test('rejects a revision restore for a different target', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(const NoteDraft(title: 'One', body: 'First'));
    await repository.saveNote(const NoteDraft(title: 'Two', body: 'Second'));
    final notes = await repository.watchNotes().first;
    final revisionId = 'mismatched-revision';
    await database
        .into(database.contentRevisions)
        .insert(
          ContentRevisionsCompanion.insert(
            id: revisionId,
            targetType: 'note',
            targetId: notes.first.id,
            body: await _encryptedLocalText(
              testCrypto(),
              'Earlier body',
              'content_revisions',
              revisionId,
              'body',
            ),
            createdAt: DateTime.now().toUtc(),
          ),
        );

    await expectLater(
      repository.restoreRevision(revisionId, 'note', notes.last.id),
      throwsArgumentError,
    );
    expect(
      (await repository.watchNotes().first).map((note) => note.body),
      containsAll(['First', 'Second']),
    );
  });

  test(
    'binds journal and message revisions to their original targets',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      final now = DateTime.now().toUtc();
      await repository.saveJournal(
        JournalEntry(
          id: 'journal-revision-a',
          systemId: localSystemId,
          title: 'A',
          body: 'first journal body',
          visibility: 'system',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.saveJournal(
        JournalEntry(
          id: 'journal-revision-b',
          systemId: localSystemId,
          title: 'B',
          body: 'second journal body',
          visibility: 'system',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.saveJournal(
        JournalEntry(
          id: 'journal-revision-a',
          systemId: localSystemId,
          title: 'A updated',
          body: 'updated journal body',
          visibility: 'system',
          createdAt: now,
          updatedAt: now.add(const Duration(seconds: 1)),
        ),
      );
      final journalRevision =
          (await repository
                  .watchRevisions('journal', 'journal-revision-a')
                  .first)
              .single;

      await repository.saveMessage(const MessageDraft(body: 'message A'));
      await repository.saveMessage(const MessageDraft(body: 'message B'));
      final messages = await repository.watchMessages().first;
      final messageA = messages.singleWhere(
        (message) => message.body == 'message A',
      );
      final messageB = messages.singleWhere(
        (message) => message.body == 'message B',
      );
      await repository.updateMessage(
        messageA.id,
        const MessageDraft(body: 'updated A'),
      );
      final messageRevision =
          (await repository.watchRevisions('message', messageA.id).first)
              .single;

      await expectLater(
        repository.restoreRevision(
          journalRevision.id,
          'journal',
          'journal-revision-b',
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.restoreRevision(messageRevision.id, 'message', messageB.id),
        throwsArgumentError,
      );
      await expectLater(
        repository.restoreRevision(journalRevision.id, 'message', messageA.id),
        throwsArgumentError,
      );

      final journals = await repository.watchJournals().first;
      expect(
        journals
            .singleWhere((journal) => journal.id == 'journal-revision-b')
            .body,
        'second journal body',
      );
      expect(
        (await repository.watchMessages().first)
            .singleWhere((message) => message.id == messageB.id)
            .body,
        'message B',
      );
    },
  );

  test(
    'keeps note revisions for edits and restores without losing the draft',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveNote(
        const NoteDraft(title: 'First title', body: '# First body'),
      );
      final note = (await repository.watchNotes().first).single;

      await repository.updateNote(
        note.id,
        const NoteDraft(title: 'Second title', body: '## Second body'),
      );

      var revisions = await repository.watchRevisions('note', note.id).first;
      expect(revisions, hasLength(1));
      expect(revisions.single.title, 'First title');
      expect(revisions.single.body, '# First body');

      await repository.restoreRevision(revisions.single.id, 'note', note.id);

      final restored = (await repository.watchNotes().first).single;
      expect(restored.title, 'First title');
      expect(restored.body, '# First body');
      revisions = await repository.watchRevisions('note', note.id).first;
      expect(revisions, hasLength(2));
      expect(
        revisions.map((revision) => revision.title),
        contains('Second title'),
      );
    },
  );

  test(
    'keeps journal revisions for edits and restores the previous entry',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      final createdAt = DateTime.utc(2026, 9, 3);
      const entryId = 'journal-history';
      await repository.saveJournal(
        JournalEntry(
          id: entryId,
          systemId: localSystemId,
          title: 'Morning',
          body: 'Initial *entry*',
          visibility: 'system',
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await repository.saveJournal(
        JournalEntry(
          id: entryId,
          systemId: localSystemId,
          title: 'Afternoon',
          body: 'Changed **entry**',
          visibility: 'system',
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      var revisions = await repository.watchRevisions('journal', entryId).first;
      expect(revisions, hasLength(1));
      expect(revisions.single.title, 'Morning');
      expect(revisions.single.body, 'Initial *entry*');

      await repository.restoreRevision(revisions.single.id, 'journal', entryId);

      final restored = (await repository.watchJournals().first).single;
      expect(restored.title, 'Morning');
      expect(restored.body, 'Initial *entry*');
      revisions = await repository.watchRevisions('journal', entryId).first;
      expect(revisions, hasLength(2));
      expect(
        revisions.map((revision) => revision.title),
        contains('Afternoon'),
      );
    },
  );

  test(
    'rolls back failed revisioned edits for notes journals and messages',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final crypto = _FailingHavenCrypto();
      final repository = LocalHavenRepository(database, crypto: crypto);
      await repository.ensureLocalSystem();

      await repository.saveNote(
        const NoteDraft(title: 'Note', body: 'original note body'),
      );
      final note = (await repository.watchNotes().first).single;
      final journalTime = DateTime.now().toUtc();
      await repository.saveJournal(
        JournalEntry(
          id: 'rollback-journal',
          systemId: localSystemId,
          title: 'Journal',
          body: 'original journal body',
          visibility: 'system',
          createdAt: journalTime,
          updatedAt: journalTime,
        ),
      );
      await repository.saveMessage(
        const MessageDraft(body: 'original message body'),
      );
      final message = (await repository.watchMessages().first).single;

      Future<void> assertRollback({
        required String targetType,
        required String targetId,
        required String table,
        required Future<void> Function() edit,
        required Future<String> Function() currentBody,
        required String originalBody,
      }) async {
        crypto.failAadFragment = 'content_revisions';
        await expectLater(edit(), throwsStateError);
        expect(await currentBody(), originalBody);
        expect(
          await repository.watchRevisions(targetType, targetId).first,
          isEmpty,
        );

        crypto.failAadFragment = '$table\u0000$targetId\u0000body';
        await expectLater(edit(), throwsStateError);
        expect(await currentBody(), originalBody);
        expect(
          await repository.watchRevisions(targetType, targetId).first,
          isEmpty,
        );
        crypto.failAadFragment = null;
      }

      await assertRollback(
        targetType: 'note',
        targetId: note.id,
        table: 'notes',
        edit: () => repository.updateNote(
          note.id,
          const NoteDraft(title: 'Note', body: 'changed note body'),
        ),
        currentBody: () async =>
            (await repository.watchNotes().first).single.body,
        originalBody: 'original note body',
      );
      await assertRollback(
        targetType: 'journal',
        targetId: 'rollback-journal',
        table: 'journal_entries',
        edit: () => repository.saveJournal(
          JournalEntry(
            id: 'rollback-journal',
            systemId: localSystemId,
            title: 'Journal',
            body: 'changed journal body',
            visibility: 'system',
            createdAt: journalTime,
            updatedAt: journalTime.add(const Duration(seconds: 1)),
          ),
        ),
        currentBody: () async => (await repository.watchJournals().first)
            .singleWhere((entry) => entry.id == 'rollback-journal')
            .body,
        originalBody: 'original journal body',
      );
      await assertRollback(
        targetType: 'message',
        targetId: message.id,
        table: 'messages',
        edit: () => repository.updateMessage(
          message.id,
          const MessageDraft(body: 'changed message body'),
        ),
        currentBody: () async => (await repository.watchMessages().first)
            .singleWhere((entry) => entry.id == message.id)
            .body,
        originalBody: 'original message body',
      );
    },
  );

  test('stores edits assigns and deletes privacy buckets', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    final member = (await repository.watchMembers().first).single;

    await repository.savePrivacyBucket(
      PrivacyBucketDraft(
        name: 'Trusted',
        description: 'People we trust',
        colorHex: '#12AB34',
        memberIds: [member.id],
      ),
    );
    var buckets = await repository.watchPrivacyBuckets().first;
    expect(buckets, hasLength(1));
    expect(buckets.single.memberIds, [member.id]);

    await repository.updatePrivacyBucket(
      buckets.single.id,
      const PrivacyBucketDraft(name: 'Close friends', colorHex: '#ABCDEF'),
    );
    buckets = await repository.watchPrivacyBuckets().first;
    expect(buckets.single.name, 'Close friends');
    expect(buckets.single.memberIds, isEmpty);

    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, Object?>;
    expect(archive['privacy_buckets'], isA<List<Object?>>());

    await repository.deletePrivacyBucket(buckets.single.id);
    expect(await repository.watchPrivacyBuckets().first, isEmpty);
  });

  test(
    'rolls back tag and named-front deletion when the parent delete fails',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'Iris'));
      final member = (await repository.watchMembers().first).single;
      final now = DateTime.now().toUtc();

      await repository.saveTag(
        Tag(
          id: 'rollback-tag',
          systemId: localSystemId,
          name: 'Grounded',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.setMemberTags(member.id, const ['rollback-tag']);
      await database.customStatement('''
CREATE TRIGGER reject_rollback_tag_delete
BEFORE DELETE ON tags
WHEN OLD.id = 'rollback-tag'
BEGIN
  SELECT RAISE(ABORT, 'injected tag delete failure');
END;
''');
      await expectLater(
        repository.deleteTag('rollback-tag'),
        throwsA(anything),
      );
      expect(
        await repository.watchTagsForMember(member.id).first,
        hasLength(1),
      );
      await database.customStatement('DROP TRIGGER reject_rollback_tag_delete');
      await repository.deleteTag('rollback-tag');
      expect(await repository.watchTagsForMember(member.id).first, isEmpty);

      await repository.saveNamedFront(
        NamedFront(
          id: 'rollback-named-front',
          systemId: localSystemId,
          name: 'Grounded',
          createdAt: now,
          updatedAt: now,
        ),
        [member.id],
      );
      await database.customStatement('''
CREATE TRIGGER reject_rollback_named_front_delete
BEFORE DELETE ON named_fronts
WHEN OLD.id = 'rollback-named-front'
BEGIN
  SELECT RAISE(ABORT, 'injected named front delete failure');
END;
''');
      await expectLater(
        repository.deleteNamedFront('rollback-named-front'),
        throwsA(anything),
      );
      expect(
        await (database.select(database.namedFrontMembers)
              ..where((row) => row.namedFrontId.equals('rollback-named-front')))
            .get(),
        hasLength(1),
      );
      await database.customStatement(
        'DROP TRIGGER reject_rollback_named_front_delete',
      );
      await repository.deleteNamedFront('rollback-named-front');
      expect(
        await (database.select(database.namedFrontMembers)
              ..where((row) => row.namedFrontId.equals('rollback-named-front')))
            .get(),
        isEmpty,
      );
    },
  );

  test('editing a tag keeps its creation time and list position', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    final now = DateTime.now().toUtc();
    for (final id in ['first', 'second']) {
      await repository.saveTag(
        Tag(
          id: id,
          systemId: localSystemId,
          name: id,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    final firstCreatedAt = DateTime.utc(2020, 1, 1);
    final secondCreatedAt = DateTime.utc(2021, 1, 1);
    await (database.update(database.tags)
          ..where((tag) => tag.id.equals('first')))
        .write(TagsCompanion(createdAt: Value(firstCreatedAt)));
    await (database.update(database.tags)
          ..where((tag) => tag.id.equals('second')))
        .write(TagsCompanion(createdAt: Value(secondCreatedAt)));

    final first = (await repository.watchTags().first).first;
    await repository.saveTag(first.copyWith(name: 'Edited'));

    final tags = await repository.watchTags().first;
    expect(tags.map((tag) => tag.id), ['first', 'second']);
    expect(tags.first.createdAt.toUtc(), firstCreatedAt);
    expect(tags.first.name, 'Edited');
  });

  test('stores groups in the local database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.saveGroup(
      const GroupDraft(
        name: 'Caretakers',
        emoji: '*',
        description: 'Internal support crew',
      ),
    );
    await repository.saveGroup(const GroupDraft(name: 'Archivists'));

    final groups = await repository.watchGroups().first;
    expect(groups.map((group) => group.name), ['Archivists', 'Caretakers']);
    expect(groups.last.emoji, '*');
    expect(groups.last.description, 'Internal support crew');

    final snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.groupCount, 2);
  });

  test('stores members in multiple groups', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveGroup(const GroupDraft(name: 'Subsystem A'));
    final groups = await repository.watchGroups().first;

    await repository.saveMember(
      MemberDraft(
        displayName: 'Iris',
        folderId: groups.first.id,
        groupIds: [for (final group in groups) group.id],
      ),
    );

    final members = await repository.watchMembers().first;
    expect(members.single.groupIds.toSet(), {
      for (final group in groups) group.id,
    });

    final groupsWithCounts = await repository.watchGroups().first;
    expect([for (final group in groupsWithCounts) group.memberCount], [1, 1]);

    await repository.updateMember(
      members.single.id,
      const MemberDraft(displayName: 'Iris', groupIds: []),
    );

    expect((await repository.watchMembers().first).single.groupIds, isEmpty);
    expect(
      [
        for (final group in await repository.watchGroups().first)
          group.memberCount,
      ],
      [0, 0],
    );
  });

  test('stores notes in the local database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.saveNote(
      const NoteDraft(title: 'Grounding', body: 'Drink water and check meds.'),
    );

    final notes = await repository.watchNotes().first;
    expect(notes, hasLength(1));
    expect(notes.single.title, 'Grounding');
    expect(notes.single.body, 'Drink water and check meds.');
    await repository.updateNote(
      notes.single.id,
      const NoteDraft(
        title: 'Grounding edited',
        body: 'Drink water and check meds before bed.',
      ),
    );
    final updatedNotes = await repository.watchNotes().first;
    expect(updatedNotes.single.title, 'Grounding edited');
    expect(updatedNotes.single.body, 'Drink water and check meds before bed.');

    final snapshot = await repository.loadHomeSnapshot();
    expect(snapshot.noteCount, 1);
  });

  test('stores messages, reminders, and notification events locally', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    final member = (await repository.watchMembers().first).single;

    await repository.saveMessage(
      MessageDraft(
        body: 'Remember to check in.',
        boardKind: 'member',
        boardMemberId: member.id,
      ),
    );
    await repository.saveReminder(
      const ReminderDraft(
        title: 'Medication',
        body: 'With water',
        scheduleText: 'Daily',
      ),
    );
    await repository.recordNotificationEvent(
      const NotificationEventDraft(
        kind: 'front',
        title: 'Front changed',
        body: 'Iris is fronting',
      ),
    );

    final messages = await repository.watchMessages().first;
    final reminders = await repository.watchReminders().first;
    final events = await repository.watchNotificationEvents().first;

    expect(messages.single.body, 'Remember to check in.');
    expect(messages.single.boardKind, 'member');
    expect(messages.single.boardMemberId, member.id);
    await repository.updateMessage(
      messages.single.id,
      const MessageDraft(body: 'Remember to check in after dinner.'),
    );
    final updatedMessages = await repository.watchMessages().first;
    expect(updatedMessages.single.body, 'Remember to check in after dinner.');
    expect(updatedMessages.single.edited, isTrue);
    var revisions = await repository
        .watchRevisions('message', updatedMessages.single.id)
        .first;
    expect(revisions, hasLength(1));
    expect(revisions.single.title, isNull);
    expect(revisions.single.body, 'Remember to check in.');
    await repository.restoreRevision(
      revisions.single.id,
      'message',
      updatedMessages.single.id,
    );
    expect(
      (await repository.watchMessages().first).single.body,
      'Remember to check in.',
    );
    revisions = await repository
        .watchRevisions('message', updatedMessages.single.id)
        .first;
    expect(revisions, hasLength(2));
    await repository.deleteMessage(updatedMessages.single.id);
    expect(await repository.watchMessages().first, isEmpty);
    final trashed = await repository.watchDeletedMessages().first;
    expect(trashed.single.id, updatedMessages.single.id);
    expect(trashed.single.body, 'Remember to check in.');
    await repository.restoreMessage(updatedMessages.single.id);
    expect(
      (await repository.watchMessages().first).single.body,
      'Remember to check in.',
    );
    await repository.deleteMessage(updatedMessages.single.id);
    await repository.purgeMessage(updatedMessages.single.id);
    expect(await repository.watchDeletedMessages().first, isEmpty);
    final tombstone = await (database.select(
      database.messages,
    )..where((row) => row.id.equals(updatedMessages.single.id))).getSingle();
    expect(tombstone.purgedAt, isNotNull);
    expect(
      await repository
          .watchRevisions('message', updatedMessages.single.id)
          .first,
      isEmpty,
    );

    expect(reminders.single.title, 'Medication');
    expect(reminders.single.scheduleText, 'Daily');
    expect(reminders.single.enabled, isTrue);
    await repository.setReminderEnabled(reminders.single.id, false);
    final disabledReminders = await repository.watchReminders().first;
    expect(disabledReminders.single.enabled, isFalse);
    expect(events.single.kind, 'front');
    expect(events.single.title, 'Front changed');
    expect(events.single.isUnread, isTrue);
    await repository.markNotificationRead(events.single.id);
    final readEvent = (await repository.watchNotificationEvents().first).single;
    expect(readEvent.isUnread, isFalse);
    await repository.markNotificationRead(events.single.id);
    expect(
      (await repository.watchNotificationEvents().first).single.readAt,
      readEvent.readAt,
    );
  });

  test(
    'keeps local chat categories, channels, and channel messages connected',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      await repository.saveChatCategory(
        const ChatCategoryDraft(name: 'Daily life', description: 'Check-ins'),
      );
      final category = (await repository.watchChatCategories().first).single;
      await repository.saveChatChannel(
        ChatChannelDraft(
          name: 'kitchen',
          categoryId: category.id,
          description: 'Food and drinks',
        ),
      );
      final channel = (await repository.watchChatChannels().first).single;
      await repository.saveMessage(
        MessageDraft(
          body: 'Tea is ready.',
          boardKind: 'channel',
          channelId: channel.id,
        ),
      );

      final message = (await repository.watchMessages().first).single;
      await repository.saveMessage(
        MessageDraft(
          body: 'I will make a cup.',
          boardKind: 'channel',
          channelId: channel.id,
          parentMessageId: message.id,
        ),
      );
      expect(message.boardKind, 'channel');
      expect(message.channelId, channel.id);
      expect(channel.name, 'kitchen');
      expect(channel.description, 'Food and drinks');

      await repository.deleteChatChannel(channel.id);
      expect(await repository.watchChatChannels().first, isEmpty);
      final historicalChannel =
          (await repository.watchChatChannels(includeArchived: true).first)
              .single;
      expect(historicalChannel.id, channel.id);
      expect(historicalChannel.categoryId, category.id);
      final retained = (await repository.watchMessages().first).singleWhere(
        (row) => row.id == message.id,
      );
      expect(retained.boardKind, 'channel');
      expect(retained.channelId, channel.id);
      final retainedMessages = await repository.watchMessages().first;
      expect(retainedMessages, hasLength(2));
      expect(
        retainedMessages
            .singleWhere((row) => row.parentMessageId != null)
            .parentMessageId,
        message.id,
      );

      await repository.deleteChatCategory(category.id);
      expect(await repository.watchChatCategories().first, isEmpty);
      expect(
        (await repository.watchChatChannels(includeArchived: true).first)
            .single
            .categoryId,
        isNull,
      );
      final categoryTombstone =
          (await repository.watchChatChannels(includeArchived: true).first)
              .single;
      expect(categoryTombstone.historicalCategoryId, category.id);
      expect(categoryTombstone.historicalCategoryName, 'Daily life');

      final archive = await repository.buildLocalArchiveJson();
      final restoredDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(restoredDatabase.close);
      final restored = testRepository(restoredDatabase);
      await restored.ensureLocalSystem();
      await restored.importLocalArchiveJson(archive);
      final restoredChannel =
          (await restored.watchChatChannels(includeArchived: true).first)
              .single;
      expect(restoredChannel.id, channel.id);
      expect(restoredChannel.categoryId, isNull);
      expect(restoredChannel.historicalCategoryId, category.id);
      expect(restoredChannel.historicalCategoryName, 'Daily life');
      final restoredMessages = await restored.watchMessages().first;
      expect(
        restoredMessages.map((row) => row.channelId),
        everyElement(channel.id),
      );
      expect(
        restoredMessages
            .singleWhere((row) => row.parentMessageId != null)
            .parentMessageId,
        message.id,
      );
    },
  );

  test(
    'after-front reminders fire only for newly started matching fronts',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'Iris'));
      await repository.saveMember(const MemberDraft(displayName: 'Juniper'));
      final members = await repository.watchMembers().first;
      final iris = members.singleWhere(
        (member) => member.displayName == 'Iris',
      );
      final juniper = members.singleWhere(
        (member) => member.displayName == 'Juniper',
      );

      Future<void> saveAfterFront({
        required String title,
        String? memberId,
        bool enabled = true,
      }) async {
        await repository.saveReminder(
          ReminderDraft(
            title: title,
            scheduleText: 'After a selected front starts',
            scheduleKind: 'after_front',
            triggerType: 'event',
            triggerMemberId: memberId,
            triggerEvent: 'front_started',
            delaySeconds: 30,
            enabled: enabled,
          ),
        );
      }

      await saveAfterFront(title: 'Any front');
      await saveAfterFront(title: 'Iris only', memberId: iris.id);
      await saveAfterFront(title: 'Juniper only', memberId: juniper.id);
      await saveAfterFront(title: 'Disabled', enabled: false);
      await repository.saveReminder(
        const ReminderDraft(
          title: 'Daily reminder',
          scheduleText: 'Daily',
          scheduleKind: 'daily',
        ),
      );

      final first = await repository.setFrontMembers([iris.id]);
      expect(first.map((reminder) => reminder.title).toSet(), {
        'Any front',
        'Iris only',
      });
      expect(first.every((reminder) => reminder.lastFiredAt != null), isTrue);
      expect(first.every((reminder) => reminder.delaySeconds == 30), isTrue);

      expect(await repository.setFrontMembers([iris.id]), isEmpty);

      final second = await repository.setFrontMembers([juniper.id]);
      expect(second.map((reminder) => reminder.title).toSet(), {
        'Any front',
        'Juniper only',
      });
    },
  );

  test('stores and updates local polls', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await repository.savePoll(
      const PollDraft(
        question: 'Dinner?',
        description: 'Pick what works tonight.',
        kind: PollKind.singleChoice,
        options: ['Soup', 'Rice', 'Soup'],
      ),
    );

    var polls = await repository.watchPolls().first;
    expect(polls, hasLength(1));
    expect(polls.single.question, 'Dinner?');
    expect(polls.single.description, 'Pick what works tonight.');
    expect(polls.single.options.map((option) => option.body), ['Soup', 'Rice']);

    await repository.togglePollOption(
      polls.single.id,
      polls.single.options.first.id,
    );
    polls = await repository.watchPolls().first;
    expect(polls.single.selectedCount, 1);
    expect(polls.single.options.first.selected, isTrue);
    var voteEvents = await repository
        .watchPollVoteEvents(polls.single.id)
        .first;
    expect(voteEvents, hasLength(1));
    expect(voteEvents.single.action, 'selected');
    expect(voteEvents.single.optionId, polls.single.options.first.id);

    await repository.togglePollOption(
      polls.single.id,
      polls.single.options.last.id,
    );
    voteEvents = await repository.watchPollVoteEvents(polls.single.id).first;
    expect(
      voteEvents.map((event) => event.action),
      containsAll(['selected', 'cleared']),
    );

    await repository.closePoll(polls.single.id);
    polls = await repository.watchPolls().first;
    expect(polls.single.closed, isTrue);

    await repository.deletePoll(polls.single.id);
    polls = await repository.watchPolls().first;
    expect(polls, isEmpty);
  });

  test(
    'does not rewrite poll semantics from an archive after voting',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.savePoll(
        const PollDraft(
          question: 'Dinner?',
          description: 'Pick one.',
          kind: PollKind.singleChoice,
          options: ['Soup', 'Rice'],
          restrictVotingToFronters: false,
        ),
      );
      var poll = (await repository.watchPolls().first).single;
      await repository.togglePollOption(poll.id, poll.options.first.id);

      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      final archivedPoll =
          (archive['polls'] as List).single as Map<String, dynamic>;
      archivedPoll['question'] = 'Changed question';
      archivedPoll['description'] = 'Changed description';
      archivedPoll['kind'] = PollKind.multipleChoice.storageValue;
      archivedPoll['restrict_voting_to_fronters'] = true;
      final archivedOptions = (archive['poll_options'] as List)
          .cast<Map<String, dynamic>>();
      archivedOptions.first['body'] = 'Changed option';
      archivedOptions.add({
        'id': '${poll.id}-option-extra',
        'poll_id': poll.id,
        'body': 'Extra option',
        'position': 2,
      });

      await repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      );

      poll = (await repository.watchPolls().first).single;
      expect(poll.question, 'Dinner?');
      expect(poll.description, 'Pick one.');
      expect(poll.kind, PollKind.singleChoice);
      expect(poll.restrictVotingToFronters, isFalse);
      expect(poll.options.map((option) => option.body), ['Soup', 'Rice']);
      expect(poll.selectedCount, 1);

      archivedPoll['closed'] = true;
      await repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      );
      expect((await repository.watchPolls().first).single.closed, isTrue);
    },
  );

  test('re-imports voted polls without assuming one vote per poll', () async {
    Future<String> votedArchive(PollKind kind, int selectedOptions) async {
      final sourceDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDatabase.close);
      final source = testRepository(sourceDatabase);
      await source.ensureLocalSystem();
      await source.savePoll(
        PollDraft(
          question: 'Dinner?',
          kind: kind,
          options: const ['Soup', 'Rice'],
        ),
      );
      final poll = (await source.watchPolls().first).single;
      for (final option in poll.options.take(selectedOptions)) {
        await source.togglePollOption(poll.id, option.id);
      }
      return source.buildLocalArchiveJson();
    }

    final singleChoiceArchive = await votedArchive(PollKind.singleChoice, 1);
    final singleChoiceTarget = AppDatabase(NativeDatabase.memory());
    addTearDown(singleChoiceTarget.close);
    final singleChoiceRepository = testRepository(singleChoiceTarget);
    await singleChoiceRepository.ensureLocalSystem();
    await singleChoiceRepository.importLocalArchiveJson(singleChoiceArchive);
    await singleChoiceRepository.importLocalArchiveJson(
      singleChoiceArchive,
      strategy: ImportConflictStrategy.update,
    );
    expect(
      (await singleChoiceRepository.watchPolls().first).single.selectedCount,
      1,
    );

    final multipleChoiceArchive = await votedArchive(
      PollKind.multipleChoice,
      2,
    );
    final multipleChoiceTarget = AppDatabase(NativeDatabase.memory());
    addTearDown(multipleChoiceTarget.close);
    final multipleChoiceRepository = testRepository(multipleChoiceTarget);
    await multipleChoiceRepository.ensureLocalSystem();
    await multipleChoiceRepository.importLocalArchiveJson(
      multipleChoiceArchive,
    );
    await multipleChoiceRepository.importLocalArchiveJson(
      multipleChoiceArchive,
      strategy: ImportConflictStrategy.update,
    );
    final multipleChoicePoll =
        (await multipleChoiceRepository.watchPolls().first).single;
    expect(multipleChoicePoll.selectedCount, 2);
  });

  for (final kind in PollKind.values) {
    test(
      'enforces a currently-fronting requirement for ${kind.label} polls',
      () async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        final repository = testRepository(database);
        await repository.ensureLocalSystem();
        await repository.saveMember(const MemberDraft(displayName: 'Iris'));
        await repository.saveMember(const MemberDraft(displayName: 'River'));
        final members = await repository.watchMembers().first;
        await repository.savePoll(
          PollDraft(
            question: 'Take a break?',
            kind: kind,
            options: const ['Yes', 'No'],
            restrictVotingToFronters: true,
          ),
        );
        var poll = (await repository.watchPolls().first).single;
        expect(poll.restrictVotingToFronters, isTrue);

        await repository.togglePollOption(poll.id, poll.options.first.id);
        poll = (await repository.watchPolls().first).single;
        expect(poll.selectedCount, 0);

        await repository.setFrontMembers([members.first.id]);
        await repository.togglePollOption(poll.id, poll.options.first.id);
        poll = (await repository.watchPolls().first).single;
        expect(poll.selectedCount, 1);
        expect(poll.options.first.selected, isTrue);

        await repository.addFrontMembers([members.last.id]);
        await repository.togglePollOption(poll.id, poll.options.last.id);
        poll = (await repository.watchPolls().first).single;
        expect(poll.options.last.selected, isTrue);
        expect(poll.selectedCount, kind == PollKind.singleChoice ? 1 : 2);
      },
    );
  }

  test('round-trips persisted poll closing and retention settings', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(sourceDatabase.close);
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();
    await source.savePoll(
      const PollDraft(
        question: 'Dinner?',
        kind: PollKind.multipleChoice,
        options: ['Soup', 'Rice'],
      ),
    );
    final sourcePoll = await sourceDatabase
        .select(sourceDatabase.polls)
        .getSingle();
    final closesAt = DateTime.utc(2026, 10, 1, 12);
    await (sourceDatabase.update(
      sourceDatabase.polls,
    )..where((poll) => poll.id.equals(sourcePoll.id))).write(
      PollsCompanion(
        restrictVotingToFronters: const Value(true),
        closesAt: Value(closesAt),
        retentionDays: const Value(30),
      ),
    );

    final archive = await source.buildLocalArchiveJson();
    final exported = jsonDecode(archive) as Map<String, dynamic>;
    final exportedPoll =
        (exported['polls'] as List).single as Map<String, dynamic>;
    expect(exportedPoll['restrict_voting_to_fronters'], isTrue);
    expect(exportedPoll['closes_at'], closesAt.toIso8601String());
    expect(exportedPoll['retention_days'], 30);

    final targetDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDatabase.close);
    final target = testRepository(targetDatabase);
    await target.ensureLocalSystem();
    await target.importLocalArchiveJson(
      archive,
      strategy: ImportConflictStrategy.update,
    );

    final restored = await targetDatabase
        .select(targetDatabase.polls)
        .getSingle();
    expect(restored.restrictVotingToFronters, isTrue);
    expect(restored.closesAt?.toUtc(), closesAt);
    expect(restored.retentionDays, 30);
  });

  test('exports a versioned local archive', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(
      const MemberDraft(displayName: 'Iris', pronouns: 'she/they'),
    );
    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveNote(
      const NoteDraft(title: 'Grounding', body: 'Drink water.'),
    );
    await repository.saveMessage(const MessageDraft(body: 'System check-in.'));
    await repository.saveReminder(
      const ReminderDraft(title: 'Meds', scheduleText: 'Daily'),
    );
    await repository.savePoll(
      const PollDraft(
        question: 'Dinner?',
        kind: PollKind.multipleChoice,
        options: ['Soup', 'Rice'],
      ),
    );
    await repository.recordNotificationEvent(
      const NotificationEventDraft(
        kind: 'front',
        title: 'Front changed',
        body: 'Iris is fronting',
      ),
    );
    final member = (await repository.watchMembers().first).single;
    final note = (await repository.watchNotes().first).single;
    final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
    await repository.saveTag(
      Tag(
        id: 'tag-grounded',
        systemId: localSystemId,
        name: 'Grounded',
        colorHex: '#80FFAA',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repository.setMemberTags(member.id, ['tag-grounded']);
    await repository.saveJournal(
      JournalEntry(
        id: 'journal-1',
        systemId: localSystemId,
        memberId: member.id,
        authorMemberId: member.id,
        title: 'Switch notes',
        body: 'Felt close to front.',
        visibility: 'system',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database
        .into(database.contentRevisions)
        .insert(
          ContentRevisionsCompanion.insert(
            id: 'revision-note-1',
            targetType: 'note',
            targetId: note.id,
            title: Value(
              await _encryptedLocalText(
                testCrypto(),
                'Grounding',
                'content_revisions',
                'revision-note-1',
                'title',
              ),
            ),
            body: await _encryptedLocalText(
              testCrypto(),
              'Drink water and breathe.',
              'content_revisions',
              'revision-note-1',
              'body',
            ),
            pinnedAt: Value(now),
            createdAt: now,
          ),
        );
    await repository.setFrontMembers([member.id]);
    final front = (await repository.watchFrontHistory().first).single;
    await database
        .into(database.frontAuditEvents)
        .insert(
          FrontAuditEventsCompanion.insert(
            id: 'front-audit-1',
            frontId: Value(front.id),
            historicalFrontId: front.id,
            beforeSnapshot: const Value(null),
            afterSnapshot: Value(
              await _encryptedLocalText(
                testCrypto(),
                '{"members":["Iris"]}',
                'front_audit_events',
                'front-audit-1',
                'after_snapshot',
              ),
            ),
            createdAt: now,
          ),
        );
    final poll = (await repository.watchPolls().first).single;
    await database
        .into(database.pollVoteEvents)
        .insert(
          PollVoteEventsCompanion.insert(
            id: 'poll-event-1',
            pollId: poll.id,
            optionId: poll.options.first.id,
            action: 'select',
            createdAt: now,
          ),
        );

    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;

    expect(archive['format'], 'pluris_haven.local_archive');
    expect(archive['version'], 3);
    expect((archive['members'] as List), hasLength(1));
    expect((archive['groups'] as List), hasLength(1));
    expect((archive['notes'] as List), hasLength(1));
    expect((archive['messages'] as List), hasLength(1));
    expect((archive['reminders'] as List), hasLength(1));
    expect((archive['tags'] as List), hasLength(1));
    expect((archive['member_tags'] as List), hasLength(1));
    expect((archive['journals'] as List), hasLength(1));
    expect((archive['journals'] as List).single['author_member_id'], member.id);
    expect((archive['content_revisions'] as List), hasLength(1));
    expect((archive['polls'] as List), hasLength(1));
    expect((archive['poll_options'] as List), hasLength(2));
    expect((archive['poll_votes'] as List), isA<List>());
    expect((archive['poll_vote_events'] as List), hasLength(1));
    expect((archive['fronts'] as List), hasLength(1));
    expect((archive['front_members'] as List), hasLength(1));
    expect((archive['front_audit_events'] as List), hasLength(1));
    expect((archive['notification_events'] as List), hasLength(1));
    expect((archive['preferences'] as List), isA<List>());
  });

  test('documents local archive table coverage', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    const archivedTables = {
      'plural_systems': 'system',
      'system_groups': 'groups',
      'members': 'members',
      'group_members': 'group_members',
      'notes': 'notes',
      'chat_categories': 'chat_categories',
      'chat_channels': 'chat_channels',
      'messages': 'messages',
      'reminders': 'reminders',
      'custom_field_definitions': 'custom_fields',
      'custom_field_values': 'custom_field_values',
      'custom_field_value_migration_provenance':
          'custom_field_value_migration_provenance',
      'polls': 'polls',
      'poll_options': 'poll_options',
      'poll_votes': 'poll_votes',
      'poll_member_votes': 'poll_member_votes',
      'front_sessions': 'fronts',
      'front_session_members': 'front_members',
      'import_records': 'import_records',
      'import_payloads': 'raw_payloads',
      'notification_events': 'notification_events',
      'app_preferences': 'preferences',
      'tags': 'tags',
      'member_tags': 'member_tags',
      'journal_entries': 'journals',
      'content_revisions': 'content_revisions',
      'front_audit_events': 'front_audit_events',
      'poll_vote_events': 'poll_vote_events',
      'named_fronts': 'named_fronts',
      'named_front_members': 'named_front_members',
      'privacy_buckets': 'privacy_buckets',
      'privacy_bucket_members': 'privacy_bucket_members',
    };
    const intentionallyLocalOnlyTables = {'background_jobs', 'pending_actions'};

    final actualTableNames = database.allTables
        .map((table) => table.actualTableName)
        .toSet();
    expect({
      ...archivedTables.keys,
      ...intentionallyLocalOnlyTables,
    }, actualTableNames);

    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    expect(archive.keys, containsAll(archivedTables.values));
  });

  test('archives only portable preference intent', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(sourceDatabase.close);
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();
    final updatedAt = DateTime.utc(2026, 9, 13);
    await sourceDatabase
        .into(sourceDatabase.appPreferences)
        .insert(
          AppPreferencesCompanion.insert(
            key: 'theme_mode',
            value: 'light',
            updatedAt: updatedAt,
          ),
        );
    await sourceDatabase
        .into(sourceDatabase.appPreferences)
        .insert(
          AppPreferencesCompanion.insert(
            key: 'app_lock_enabled',
            value: 'true',
            updatedAt: updatedAt,
          ),
        );
    await sourceDatabase
        .into(sourceDatabase.appPreferences)
        .insert(
          AppPreferencesCompanion.insert(
            key: 'local_api.clients.v1',
            value: 'v2:not-portable',
            updatedAt: updatedAt,
          ),
        );

    final archive = jsonDecode(
      await source.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    final preferences = (archive['preferences'] as List)
        .cast<Map<String, dynamic>>();
    expect(preferences, hasLength(1));
    expect(preferences.single['key'], 'theme_mode');
    expect(preferences.single['value'], 'light');
  });

  test(
    'reports only changed portable preferences as import conflicts',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.setThemeMode(HavenThemeMode.dark);
      await repository.setAppLockEnabled(true);

      expect(
        await repository.hasPortablePreferenceConflict({
          'theme_mode': 'dark',
          'app_lock_enabled': 'false',
        }),
        isFalse,
      );
      expect(
        await repository.hasPortablePreferenceConflict({
          'font_family': 'serif',
        }),
        isFalse,
      );
      expect(
        await repository.hasPortablePreferenceConflict({'theme_mode': 'light'}),
        isTrue,
      );
    },
  );

  test(
    'does not activate device or security-local preferences from an archive',
    () async {
      final sourceDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDatabase.close);
      final source = testRepository(sourceDatabase);
      await source.ensureLocalSystem();
      await sourceDatabase
          .into(sourceDatabase.appPreferences)
          .insert(
            AppPreferencesCompanion.insert(
              key: 'theme_mode',
              value: 'dark',
              updatedAt: DateTime.utc(2026, 9, 14),
            ),
          );

      final archive = jsonDecode(
        await source.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      (archive['preferences'] as List).addAll([
        {
          'key': 'app_lock_enabled',
          'value': 'true',
          'updated_at': '2026-09-14T00:00:00.000Z',
        },
        {
          'key': 'local_api.clients.v1',
          'value': 'v2:not-portable',
          'updated_at': '2026-09-14T00:00:00.000Z',
        },
      ]);

      final targetDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(targetDatabase.close);
      final target = testRepository(targetDatabase);
      await target.ensureLocalSystem();
      await target.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      );

      final preferences = await targetDatabase
          .select(targetDatabase.appPreferences)
          .get();
      expect(preferences.map((preference) => preference.key), ['theme_mode']);
      expect(preferences.single.value, 'dark');
    },
  );

  test('imports a local archive into an empty database', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();

    await source.saveMember(
      const MemberDraft(displayName: 'Iris', pronouns: 'she/they'),
    );
    await source.saveGroup(const GroupDraft(name: 'Caretakers'));
    await source.saveNote(
      const NoteDraft(title: 'Grounding', body: 'Drink water.'),
    );
    await source.saveMessage(const MessageDraft(body: 'System check-in.'));
    await source.saveReminder(
      const ReminderDraft(title: 'Meds', scheduleText: 'Daily'),
    );
    await source.savePoll(
      const PollDraft(
        question: 'Dinner?',
        kind: PollKind.multipleChoice,
        options: ['Soup', 'Rice'],
      ),
    );
    await source.recordNotificationEvent(
      const NotificationEventDraft(
        kind: 'front',
        title: 'Front changed',
        body: 'Iris is fronting',
      ),
    );
    final member = (await source.watchMembers().first).single;
    await source.saveReminder(
      ReminderDraft(
        title: 'Check in after fronting',
        scheduleText: 'After Iris fronts',
        scheduleKind: 'after_front',
        triggerType: 'event',
        triggerMemberId: member.id,
        triggerEvent: 'front_started',
        delaySeconds: 45,
      ),
    );
    final group = (await source.watchGroups().first).single;
    final note = (await source.watchNotes().first).single;
    final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
    await source.updateMember(
      member.id,
      MemberDraft(
        displayName: member.displayName,
        pronouns: member.pronouns,
        folderId: group.id,
      ),
    );
    await source.saveTag(
      Tag(
        id: 'tag-grounded',
        systemId: localSystemId,
        name: 'Grounded',
        colorHex: '#80FFAA',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await source.setMemberTags(member.id, ['tag-grounded']);
    await source.saveJournal(
      JournalEntry(
        id: 'journal-1',
        systemId: localSystemId,
        memberId: member.id,
        authorMemberId: member.id,
        title: 'Switch notes',
        body: 'Felt close to front.',
        visibility: 'system',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await sourceDatabase
        .into(sourceDatabase.contentRevisions)
        .insert(
          ContentRevisionsCompanion.insert(
            id: 'revision-note-1',
            targetType: 'note',
            targetId: note.id,
            title: Value(
              await _encryptedLocalText(
                testCrypto(),
                'Grounding',
                'content_revisions',
                'revision-note-1',
                'title',
              ),
            ),
            body: await _encryptedLocalText(
              testCrypto(),
              'Drink water and breathe.',
              'content_revisions',
              'revision-note-1',
              'body',
            ),
            pinnedAt: Value(now),
            createdAt: now,
          ),
        );
    await source.setFrontMembers([member.id]);
    final front = (await source.watchFrontHistory().first).single;
    await sourceDatabase
        .into(sourceDatabase.frontAuditEvents)
        .insert(
          FrontAuditEventsCompanion.insert(
            id: 'front-audit-1',
            frontId: Value(front.id),
            historicalFrontId: front.id,
            beforeSnapshot: const Value(null),
            afterSnapshot: Value(
              await _encryptedLocalText(
                testCrypto(),
                '{"members":["Iris"]}',
                'front_audit_events',
                'front-audit-1',
                'after_snapshot',
              ),
            ),
            createdAt: now,
          ),
        );
    final poll = (await source.watchPolls().first).single;
    await sourceDatabase
        .into(sourceDatabase.pollVoteEvents)
        .insert(
          PollVoteEventsCompanion.insert(
            id: 'poll-event-1',
            pollId: poll.id,
            optionId: poll.options.first.id,
            action: 'select',
            createdAt: now,
          ),
        );

    final archive = await source.buildLocalArchiveJson();
    final sourceArchive = jsonDecode(archive) as Map<String, dynamic>;
    expect(sourceArchive['group_members'], hasLength(1));
    expect(sourceArchive['member_tags'], hasLength(1));
    expect(sourceArchive['journals'], hasLength(1));
    expect(
      (sourceArchive['journals'] as List).single['author_member_id'],
      member.id,
    );
    expect(sourceArchive['content_revisions'], hasLength(1));
    expect(sourceArchive['front_audit_events'], hasLength(1));
    expect(sourceArchive['poll_vote_events'], hasLength(1));
    await sourceDatabase.close();

    final targetDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDatabase.close);
    final target = testRepository(targetDatabase);
    await target.ensureLocalSystem();

    await target.importLocalArchiveJson(
      archive,
      strategy: ImportConflictStrategy.update,
      fileName: 'backup.json',
    );

    expect(await target.watchMembers().first, hasLength(1));
    final importedGroups = await target.watchGroups().first;
    expect(importedGroups, hasLength(1));
    expect(importedGroups.single.memberCount, 1);
    expect(await target.watchNotes().first, hasLength(1));
    expect(await target.watchMessages().first, hasLength(1));
    final importedReminders = await target.watchReminders().first;
    expect(importedReminders, hasLength(2));
    final afterFrontReminder = importedReminders.singleWhere(
      (reminder) => reminder.scheduleKind == 'after_front',
    );
    expect(afterFrontReminder.triggerType, 'event');
    expect(afterFrontReminder.triggerMemberId, member.id);
    expect(afterFrontReminder.triggerEvent, 'front_started');
    expect(afterFrontReminder.delaySeconds, 45);
    final importedMembers = await target.watchMembers().first;
    final importedMember = importedMembers.single;
    expect(await target.watchTags().first, hasLength(1));
    expect(
      (await target.watchTagsForMember(importedMember.id).first).single.name,
      'Grounded',
    );
    expect(
      await target.watchJournals(memberId: importedMember.id).first,
      hasLength(1),
    );
    expect(await target.watchRevisions('note', note.id).first, hasLength(1));
    final polls = await target.watchPolls().first;
    expect(polls, hasLength(1));
    expect(polls.single.options, hasLength(2));
    expect(
      await target.watchPollVoteEvents(polls.single.id).first,
      hasLength(1),
    );
    expect(await target.watchNotificationEvents().first, hasLength(1));
    final importedFronts = await target.watchFrontHistory().first;
    expect(importedFronts, hasLength(1));
    expect(
      await target.watchFrontAuditEvents(importedFronts.single.id).first,
      hasLength(1),
    );
    final targetArchive = jsonDecode(
      await target.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    expect(targetArchive['group_members'], hasLength(1));
    expect(targetArchive['member_tags'], hasLength(1));
    expect(targetArchive['journals'], hasLength(1));
    expect(
      (targetArchive['journals'] as List).single['author_member_id'],
      member.id,
    );
    expect(targetArchive['content_revisions'], hasLength(1));
    expect(targetArchive['front_audit_events'], hasLength(1));
    expect(targetArchive['poll_vote_events'], hasLength(1));
    expect(
      (targetArchive['import_records'] as List).single['file_name'],
      'backup.json',
    );

    final snapshot = await target.loadHomeSnapshot();
    expect(snapshot.memberCount, 1);
    expect(snapshot.groupCount, 1);
    expect(snapshot.noteCount, 1);
    expect(snapshot.frontHistoryCount, 1);

    final importRecords = await targetDatabase
        .select(targetDatabase.importRecords)
        .get();
    expect(importRecords, hasLength(1));
    expect(importRecords.single.source, 'plurishaven_archive');
    expect(importRecords.single.fileName, isNot('backup.json'));
  });

  test('rehearses a restore without changing the current database', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();
    await source.saveMember(
      const MemberDraft(displayName: 'Iris', pronouns: 'she/they'),
    );
    await source.saveGroup(const GroupDraft(name: 'Caretakers'));
    await source.saveNote(
      const NoteDraft(title: 'Grounding', body: 'Drink water.'),
    );
    final member = (await source.watchMembers().first).single;
    final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
    await source.saveTag(
      Tag(
        id: 'tag-grounded',
        systemId: localSystemId,
        name: 'Grounded',
        colorHex: '#80FFAA',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await source.setMemberTags(member.id, ['tag-grounded']);
    await source.saveJournal(
      JournalEntry(
        id: 'journal-1',
        systemId: localSystemId,
        memberId: member.id,
        title: 'Switch notes',
        body: 'Felt close to front.',
        visibility: 'system',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final archive = await source.buildLocalArchiveJson();
    await sourceDatabase.close();

    final targetDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDatabase.close);
    final target = testRepository(targetDatabase);
    await target.ensureLocalSystem();

    final rehearsal = await target.rehearseLocalArchiveRestore(
      archive,
      strategy: ImportConflictStrategy.update,
      fileName: 'backup.json',
    );

    expect(rehearsal.canRestore, isTrue);
    expect(rehearsal.error, isNull);
    expect(rehearsal.counts['members'], 1);
    expect(rehearsal.counts['groups'], 1);
    expect(rehearsal.counts['notes'], 1);
    expect(rehearsal.counts['tags'], 1);
    expect(rehearsal.counts['member_tags'], 1);
    expect(rehearsal.counts['journals'], 1);
    expect(rehearsal.counts['import_records'], 1);
    expect(await target.watchMembers().first, isEmpty);
    expect(await target.watchGroups().first, isEmpty);
    expect(await target.watchNotes().first, isEmpty);
    expect(await target.watchTags().first, isEmpty);
    expect(await target.watchJournals().first, isEmpty);
  });

  test('reports restore rehearsal failures without throwing', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    final rehearsal = await repository.rehearseLocalArchiveRestore(
      '{"format":"wrong"}',
      fileName: 'broken.json',
    );

    expect(rehearsal.canRestore, isFalse);
    expect(rehearsal.error, contains('Unsupported archive format'));
    expect(await repository.watchMembers().first, isEmpty);
  });

  test('imports normalized external archives', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    final normalized = normalizeImportTextToLocalArchive(
      source: ImportSource.simplyPlural,
      fileName: 'simply-plural.json',
      importedAt: DateTime.utc(2026),
      text: '''
{
  "system": {"name": "Imported system"},
  "members": [{"id": "m1", "name": "Iris", "pronouns": "she/they"}],
  "frontHistory": [
    {"id": "f1", "startedAt": "2026-01-01T12:00:00Z", "members": ["m1"]}
  ],
  "messages": [{"id": "msg1", "body": "hello"}]
}
''',
    );

    await repository.importLocalArchiveJson(
      normalized.archiveJson,
      source: ImportSource.simplyPlural,
      fileName: 'simply-plural.json',
    );

    final members = await repository.watchMembers().first;
    final fronts = await repository.watchFrontHistory().first;
    final messages = await repository.watchMessages().first;

    expect(members.single.displayName, 'Iris');
    expect(members.single.pronouns, 'she/they');
    expect(fronts.single.label, 'Iris');
    expect(messages.single.body, 'hello');

    final importRecords = await database.select(database.importRecords).get();
    expect(importRecords.single.source, 'simplyplural_file');

    final payloads = await database.select(database.importPayloads).get();
    expect(payloads, isEmpty);

    final reExported = await repository.buildLocalArchiveJson();
    expect(reExported, contains('"raw_payloads"'));
    expect(reExported, isNot(contains('"collection": "members"')));
  });

  test('publishes OpenPlural records and dedupes a repeat import', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    final normalized = normalizeImportTextToLocalArchive(
      source: ImportSource.openPlural,
      fileName: 'openplural.json',
      importedAt: DateTime.utc(2026),
      text: '''
{"openplural_version":"0.1","members":[{"id":"m1","name":"Iris"}],"front_periods":[{"id":"f1","started_at":"2026-01-01T00:00:00Z","assignments":[{"member_id":"m1"}]}],"extensions":{"sheaf":{"future_data":{"kept":true}}}}
''',
    );

    await repository.importLocalArchiveJson(
      normalized.archiveJson,
      source: ImportSource.openPlural,
      fileName: normalized.fileName,
    );
    await repository.importLocalArchiveJson(
      normalized.archiveJson,
      source: ImportSource.openPlural,
      fileName: normalized.fileName,
    );

    expect(await repository.watchMembers().first, hasLength(1));
    expect(await repository.watchFrontHistory().first, hasLength(1));
    final records = await database.select(database.importRecords).get();
    expect(records, hasLength(2));
    expect(
      records.map((record) => record.source),
      everyElement('openplural_file'),
    );
    final payloads = await database.select(database.importPayloads).get();
    expect(
      payloads.map((payload) => payload.collection),
      contains('openplural_extensions'),
    );
  });

  for (final fixture in const [
    (
      source: ImportSource.tupperbox,
      fileName: 'tupperbox-roster.json',
      expectedMembers: 1,
      expectedFronts: 0,
    ),
    (
      source: ImportSource.pluralSpace,
      fileName: 'pluralspace-export.json',
      expectedMembers: 1,
      expectedFronts: 1,
    ),
    (
      source: ImportSource.ampersand,
      fileName: 'ampersand-database.json',
      expectedMembers: 1,
      expectedFronts: 1,
    ),
  ]) {
    test(
      'publishes and dedupes the sanitised ${fixture.source.name} fixture',
      () async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        final repository = testRepository(database);
        await repository.ensureLocalSystem();
        final text = await File('test/fixtures/imports/${fixture.fileName}')
            .readAsString();
        final preview = previewImportText(
          fileName: fixture.fileName,
          text: text,
          selectedSource: fixture.source,
        );
        expect(preview.canApply, isTrue, reason: fixture.source.name);

        final normalized = normalizeImportTextToLocalArchive(
          source: fixture.source,
          fileName: fixture.fileName,
          text: text,
          importedAt: DateTime.utc(2026),
        );
        await repository.importLocalArchiveJson(
          normalized.archiveJson,
          source: fixture.source,
          fileName: normalized.fileName,
        );
        await repository.importLocalArchiveJson(
          normalized.archiveJson,
          source: fixture.source,
          fileName: normalized.fileName,
        );

        expect(
          await repository.watchMembers().first,
          hasLength(fixture.expectedMembers),
        );
        expect(
          await repository.watchFrontHistory().first,
          hasLength(fixture.expectedFronts),
        );
        final records = await database.select(database.importRecords).get();
        expect(records, hasLength(2));
        expect(
          records.map((record) => record.source),
          everyElement(fixture.source.jobSource),
        );
      },
    );
  }

  test(
    're-imports Simply Plural front history without foreign key failures',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      final normalized = normalizeImportTextToLocalArchive(
        source: ImportSource.simplyPlural,
        fileName: 'simply-plural.json',
        importedAt: DateTime.utc(2026),
        text: '''
{
  "users": [{"_id": "owner1", "username": "Imported system"}],
  "members": [{"_id": "m1", "name": "Iris"}],
  "frontStatuses": [{"_id": "cf1", "name": "Asleep"}],
  "frontHistory": [
    {
      "_id": "f1",
      "member": "m1",
      "custom": false,
      "customStatus": "blurry",
      "startTime": 1767225600000,
      "endTime": 1767229200000
    },
    {
      "_id": "f2",
      "member": "cf1",
      "custom": true,
      "customStatus": "Asleep",
      "startTime": 1767232800000,
      "endTime": 1767236400000
    }
  ],
  "securityLogs": [{"_id": "log1", "kind": "login"}]
}
''',
      );

      await repository.importLocalArchiveJson(
        normalized.archiveJson,
        source: ImportSource.simplyPlural,
        fileName: 'simply-plural.json',
      );
      await repository.importLocalArchiveJson(
        normalized.archiveJson,
        source: ImportSource.simplyPlural,
        fileName: 'simply-plural.json',
      );

      final members = await repository
          .watchMembers(includeArchived: true)
          .first;
      final fronts = await repository.watchFrontHistory().first;
      final namedFronts = await repository.watchNamedFronts().first;
      final payloads = await database.select(database.importPayloads).get();

      expect(members.map((member) => member.displayName), contains('Iris'));
      expect(
        members.map((member) => member.displayName),
        isNot(contains('Asleep')),
      );
      expect(namedFronts.map((front) => front.customLabel), contains('Asleep'));
      expect(fronts, hasLength(2));
      expect(fronts.map((front) => front.label), contains('Asleep'));
      expect(
        fronts.singleWhere((front) => front.label == 'Iris').statusNote,
        'blurry',
      );
      await repository.applyNamedFront(namedFronts.single.id);
      final home = await repository.watchHomeSnapshot().first;
      expect(home.currentFrontLabel, 'Asleep');
      final exported = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      final exportedFronts = (exported['fronts'] as List)
          .cast<Map<String, dynamic>>();
      expect(
        exportedFronts.any((front) => front['status_note'] == 'blurry'),
        isTrue,
      );
      expect(
        payloads.map((payload) => payload.collection),
        contains('securityLogs'),
      );
      final retained = await repository.watchRetainedImportPayloads().first;
      expect(retained, hasLength(1));
      expect(retained.single.collections, contains('securityLogs'));
      await repository.deleteRetainedImportPayloads(
        retained.single.importRecordId,
      );
      expect(await database.select(database.importPayloads).get(), isEmpty);
    },
  );

  test('runs queued import jobs from the local database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    final normalized = normalizeImportTextToLocalArchive(
      source: ImportSource.simplyPlural,
      fileName: 'simply-plural.json',
      importedAt: DateTime.utc(2026),
      text: '''
{
  "members": [{"id": "m1", "name": "Iris", "pronouns": "she/they"}]
}
''',
    );

    final jobId = await repository.enqueueImportArchiveJob(
      normalized.archiveJson,
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.simplyPlural,
      fileName: 'simply-plural.json',
    );

    var jobs = await repository.watchBackgroundJobs().first;
    expect(jobs.single.id, jobId);
    expect(jobs.single.status, 'queued');

    expect(await repository.runQueuedImportJobs(), isTrue);

    jobs = await repository.watchBackgroundJobs().first;
    expect(jobs.single.status, 'done');

    final members = await repository.watchMembers().first;
    expect(members.single.displayName, 'Iris');
  });

  test('stores imported avatar assets locally', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    final archive = normalizeImportTextToLocalArchive(
      source: ImportSource.simplyPlural,
      fileName: 'sp.json',
      importedAt: DateTime.utc(2026),
      text: '''
{
  "members": [{"_id": "m1", "name": "Iris", "avatarUuid": "avatar-1"}]
}
''',
      avatarAssets: [
        ImportAvatarAsset(
          id: 'avatar-1',
          name: 'avatars/avatar-1.png',
          mimeType: 'image/png',
          bytes: Uint8List.fromList([
            0x89,
            0x50,
            0x4e,
            0x47,
            0x0d,
            0x0a,
            0x1a,
            0x0a,
          ]),
        ),
      ],
    );

    await repository.importLocalArchiveJson(
      archive.archiveJson,
      source: ImportSource.simplyPlural,
      fileName: 'sp.json',
    );

    final member = (await repository.watchMembers().first).single;
    expect(member.avatarUrl, startsWith('local-avatar:'));
    expect(member.avatarUrl, endsWith('.png'));
  });

  test(
    'rejects duplicate imported avatar IDs before database writes',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      final repository = testRepository(database);
      await repository.ensureLocalSystem();

      await expectLater(
        repository.importLocalArchiveJson('''
{
  "format": "pluris_haven.local_archive",
  "version": 1,
  "members": [
    {"id": "m1", "display_name": "Iris", "avatar_url": "local-avatar:avatar-1"}
  ],
  "avatar_assets": [
    {
      "id": "avatar-1",
      "name": "first.png",
      "bytes_base64": "iVBORw0KGgo="
    },
    {
      "id": "avatar-1",
      "name": "second.png",
      "bytes_base64": "iVBORw0KGgo="
    }
  ]
}
'''),
        throwsFormatException,
      );

      expect(await repository.watchMembers().first, isEmpty);
    },
  );

  test('uses avatar bytes instead of a misleading source extension', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    final archive = normalizeImportTextToLocalArchive(
      source: ImportSource.simplyPlural,
      fileName: 'sp.json',
      importedAt: DateTime.utc(2026),
      text: '''
{
  "members": [{"_id": "m1", "name": "Iris", "avatarUuid": "avatar-1"}]
}
''',
      avatarAssets: [
        ImportAvatarAsset(
          id: 'avatar-1',
          name: 'avatars/avatar-1.png',
          mimeType: 'image/png',
          bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]),
        ),
      ],
    );

    await repository.importLocalArchiveJson(
      archive.archiveJson,
      source: ImportSource.simplyPlural,
      fileName: 'sp.json',
    );

    final member = (await repository.watchMembers().first).single;
    expect(member.avatarUrl, endsWith('.jpg'));
    final exported = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    final assets = (exported['avatar_assets'] as List)
        .cast<Map<String, dynamic>>();
    expect(assets.single['mime_type'], 'image/jpeg');
  });

  test('does not retain an unavailable remote avatar as local data', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.importLocalArchiveJson('''
{
  "format": "pluris_haven.local_archive",
  "version": 1,
  "system": null,
  "members": [
    {
      "id": "m1",
      "display_name": "Iris",
      "avatar_url": "http://127.0.0.1:1/unavailable.png"
    }
  ]
}
''');

    final member = (await repository.watchMembers().first).single;
    expect(member.avatarUrl, isNull);
    final exported = await repository.buildLocalArchiveJson();
    expect(exported, isNot(contains('127.0.0.1')));
  });

  test('does not export device-local avatar paths or URIs', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(
      const MemberDraft(
        displayName: 'File URI',
        avatarUrl: 'file:///data/user/0/works.endoftime.plurishaven/avatar.png',
      ),
    );
    await repository.saveMember(
      const MemberDraft(
        displayName: 'Document URI',
        avatarUrl: 'content://com.android.providers.media/avatar/42',
      ),
    );
    await repository.saveMember(
      const MemberDraft(
        displayName: 'Absolute path',
        avatarUrl: '/data/user/0/works.endoftime.plurishaven/avatar.png',
      ),
    );

    final archive = await repository.buildLocalArchiveJson();
    final decoded = jsonDecode(archive) as Map<String, dynamic>;
    final members = (decoded['members'] as List).cast<Map<String, dynamic>>();

    expect(members.map((member) => member['avatar_url']), everyElement(isNull));
    expect(archive, isNot(contains('file://')));
    expect(archive, isNot(contains('content://')));
    expect(archive, isNot(contains('/data/user/0/')));
  });
}

Future<String> _encryptedLocalText(
  HavenCrypto crypto,
  String value,
  String table,
  String rowId,
  String column,
) async {
  final ciphertext = await crypto.encrypt(
    value,
    aad: 'pluris-haven:local-text:v2\u0000$table\u0000$rowId\u0000$column',
  );
  return 'ph2:$ciphertext';
}

Future<String> _legacyLocalText(SecretKey masterKey, String value) async {
  final rawKey = await masterKey.extractBytes();
  final keyHash = await Sha256().hash([
    ...utf8.encode('pluris-haven:content:v1'),
    0,
    ...rawKey,
  ]);
  final secretBox = await Xchacha20.poly1305Aead().encrypt(
    utf8.encode(value),
    secretKey: SecretKey(keyHash.bytes.sublist(0, 32)),
  );
  return 'ph1:${base64Url.encode(secretBox.concatenation())}';
}

class _CountingHavenCrypto extends HavenCrypto {
  _CountingHavenCrypto()
    : super(SecretKey(List<int>.filled(32, 0x42, growable: false)));

  int decryptCalls = 0;

  @override
  Future<String?> decrypt(String? ciphertext, {String aad = ''}) {
    decryptCalls++;
    return super.decrypt(ciphertext, aad: aad);
  }
}

class _FailingHavenCrypto extends HavenCrypto {
  _FailingHavenCrypto()
    : super(SecretKey(List<int>.filled(32, 0x42, growable: false)));

  String? failAadFragment;

  @override
  Future<String?> encrypt(String? plaintext, {String aad = ''}) {
    if (failAadFragment != null && aad.contains(failAadFragment!)) {
      throw StateError('Injected local text encryption failure.');
    }
    return super.encrypt(plaintext, aad: aad);
  }
}
