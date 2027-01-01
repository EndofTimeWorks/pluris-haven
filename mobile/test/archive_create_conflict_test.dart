import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pluris_haven/data/import/import_sources.dart';
import 'package:pluris_haven/data/local/app_database.dart';
import 'package:pluris_haven/data/local/haven_repository.dart';

import 'test_repository.dart';

void main() {
  test(
    'native archive with broken links leaves local records unchanged',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveNote(
        const NoteDraft(title: 'Local', body: 'Keep me'),
      );
      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      archive['group_members'] = [
        {'group_id': 'missing-group', 'member_id': 'missing-member'},
      ];
      final archiveJson = jsonEncode(archive);

      final rehearsal = await repository.rehearseLocalArchiveRestore(
        archiveJson,
        strategy: ImportConflictStrategy.update,
      );
      expect(rehearsal.canRestore, isFalse);
      expect(rehearsal.error, contains('broken record links (1)'));
      await expectLater(
        repository.importLocalArchiveJson(
          archiveJson,
          strategy: ImportConflictStrategy.update,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('broken record links'),
          ),
        ),
      );
      final notes = await repository.watchNotes().first;
      expect(notes, hasLength(1));
      expect(notes.single.body, 'Keep me');
    },
  );

  test('unknown archive data fails before any record is changed', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(const NoteDraft(title: 'Local', body: 'Keep me'));
    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    archive['notes'] = [
      {'id': 'new-note', 'title': 'New', 'body': 'Do not import me'},
    ];
    archive['future_records'] = [
      {'id': 'future-record', 'body': 'Must not disappear'},
    ];

    final rehearsal = await repository.rehearseLocalArchiveRestore(
      jsonEncode(archive),
      strategy: ImportConflictStrategy.update,
    );
    expect(rehearsal.canRestore, isFalse);
    expect(rehearsal.error, contains('future_records'));
    await expectLater(
      repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      ),
      throwsFormatException,
    );
    final notes = await repository.watchNotes().first;
    expect(notes.single.body, 'Keep me');
    expect(notes, hasLength(1));

    archive['future_records'] = [];
    (archive['notes'] as List).single['future_body'] = 'Must not disappear';
    await expectLater(
      repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('notes.future_body'),
        ),
      ),
    );
    expect((await repository.watchNotes().first).single.body, 'Keep me');

    (archive['notes'] as List).single['future_body'] = '';
    expect(
      (await repository.rehearseLocalArchiveRestore(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.update,
      )).canRestore,
      isTrue,
    );
  });

  test('Create rehearsal detects a collision in the destination', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(const NoteDraft(title: 'Local', body: 'Keep me'));
    final archive = await repository.buildLocalArchiveJson();

    final rehearsal = await repository.rehearseLocalArchiveRestore(
      archive,
      strategy: ImportConflictStrategy.create,
    );

    expect(rehearsal.canRestore, isFalse);
    expect(rehearsal.error, contains('same archive ID'));
    expect((await repository.watchNotes().first).single.body, 'Keep me');

    final freshDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(freshDatabase.close);
    final fresh = testRepository(freshDatabase);
    await fresh.ensureLocalSystem();
    final freshRehearsal = await fresh.rehearseLocalArchiveRestore(
      archive,
      strategy: ImportConflictStrategy.create,
    );
    expect(freshRehearsal.canRestore, isTrue, reason: freshRehearsal.error);
    await fresh.importLocalArchiveJson(
      archive,
      strategy: ImportConflictStrategy.create,
    );
    expect((await fresh.watchNotes().first).single.body, 'Keep me');
  });

  test(
    'Repeated custom field IDs are rejected for every import choice',
    () async {
      final sourceDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDatabase.close);
      final source = testRepository(sourceDatabase);
      await source.ensureLocalSystem();
      await source.saveCustomField(const CustomFieldDraft(name: 'Mood'));
      final archive = jsonDecode(
        await source.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      final fields = archive['custom_fields'] as List;
      fields.add(Map<String, dynamic>.from(fields.single as Map));

      for (final strategy in ImportConflictStrategy.values) {
        final targetDatabase = AppDatabase(NativeDatabase.memory());
        addTearDown(targetDatabase.close);
        final target = testRepository(targetDatabase);
        await target.ensureLocalSystem();
        await expectLater(
          target.importLocalArchiveJson(
            jsonEncode(archive),
            strategy: strategy,
          ),
          throwsFormatException,
        );
        expect(await target.watchCustomFields().first, isEmpty);
      }
    },
  );

  test('Repeated note IDs are rejected for every import choice', () async {
    final sourceDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(sourceDatabase.close);
    final source = testRepository(sourceDatabase);
    await source.ensureLocalSystem();
    await source.saveNote(const NoteDraft(title: 'First', body: 'One'));
    final archive = jsonDecode(
      await source.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    final notes = archive['notes'] as List;
    notes.add(Map<String, dynamic>.from(notes.single as Map));

    for (final strategy in ImportConflictStrategy.values) {
      final targetDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(targetDatabase.close);
      final target = testRepository(targetDatabase);
      await target.ensureLocalSystem();
      await expectLater(
        target.importLocalArchiveJson(jsonEncode(archive), strategy: strategy),
        throwsFormatException,
      );
      expect(await target.watchNotes().first, isEmpty);
    }
  });

  test('Create rejects a reused note ID before adding other records', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(const NoteDraft(title: 'Local', body: 'Keep me'));
    final archive = jsonDecode(
      await repository.buildLocalArchiveJson(),
    ) as Map<String, dynamic>;
    ((archive['notes'] as List).single as Map<String, dynamic>)['body'] =
        'Imported replacement';
    (archive['groups'] as List).add({'id': 'new-group', 'name': 'New group'});

    await expectLater(
      repository.importLocalArchiveJson(
        jsonEncode(archive),
        strategy: ImportConflictStrategy.create,
      ),
      throwsFormatException,
    );
    expect((await repository.watchNotes().first).single.body, 'Keep me');
    expect(await repository.watchGroups().first, isEmpty);
  });

  test(
    'Create rejects a reused front ID without ending the active front',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final member = (await repository.watchMembers().first).single;
      await repository.setFrontMembers([member.id]);
      final active = (await repository.watchFrontHistory().first).single;
      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      archive['members'] = [];
      archive['front_members'] = [];

      await expectLater(
        repository.importLocalArchiveJson(
          jsonEncode(archive),
          strategy: ImportConflictStrategy.create,
        ),
        throwsFormatException,
      );
      final after = (await repository.watchFrontHistory().first).single;
      expect(after.id, active.id);
      expect(after.endedAt, isNull);
    },
  );

  test(
    'Create does not silently skip a reused member ID or add linked records',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = testRepository(database);
      await repository.ensureLocalSystem();
      await repository.saveMember(const MemberDraft(displayName: 'River'));
      final archive = jsonDecode(
        await repository.buildLocalArchiveJson(),
      ) as Map<String, dynamic>;
      ((archive['members'] as List).single
              as Map<String, dynamic>)['display_name'] =
          'Changed River';
      (archive['groups'] as List).add({'id': 'new-group', 'name': 'New group'});

      await expectLater(
        repository.importLocalArchiveJson(
          jsonEncode(archive),
          strategy: ImportConflictStrategy.create,
        ),
        throwsFormatException,
      );
      expect(
        (await repository.watchMembers().first).single.displayName,
        'River',
      );
      expect(await repository.watchGroups().first, isEmpty);
    },
  );
}
