import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pluris_haven/data/import/import_sources.dart';
import 'package:pluris_haven/data/local/app_database.dart';
import 'package:pluris_haven/data/local/haven_repository.dart';
import 'package:pluris_haven/data/local/local_migrations.dart';

import 'test_repository.dart';

void main() {
  test('completed import job no longer retains its complete source', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(
      const NoteDraft(title: 'Private', body: 'unique source marker'),
    );
    final archive = await repository.buildLocalArchiveJson();
    final jobId = await repository.enqueueImportArchiveJob(
      archive,
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );

    final queued = await database.select(database.backgroundJobs).getSingle();
    final aad =
        'pluris-haven:local-text:v2\u0000background_jobs\u0000$jobId\u0000payload_json';
    final queuedText = await testCrypto().decrypt(
      queued.payloadJson.substring('ph2:'.length),
      aad: aad,
    );
    expect(queuedText, contains('unique source marker'));

    expect(await repository.runQueuedImportJobs(), isTrue);
    final completed = await database
        .select(database.backgroundJobs)
        .getSingle();
    expect(completed.status, 'done');
    final completedText = await testCrypto().decrypt(
      completed.payloadJson.substring('ph2:'.length),
      aad: aad,
    );
    expect(completedText, isNot(contains('unique source marker')));
    expect(await repository.watchNotes().first, hasLength(1));
  });

  test('startup clears older completed jobs without losing queued work', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(
      const NoteDraft(title: 'Private', body: 'legacy source marker'),
    );
    final archive = await repository.buildLocalArchiveJson();
    final oldJobId = await repository.enqueueImportArchiveJob(
      archive,
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );
    final queuedJobId = await repository.enqueueImportArchiveJob(
      archive,
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );
    await (database.update(database.backgroundJobs)
          ..where((job) => job.id.equals(oldJobId)))
        .write(const BackgroundJobsCompanion(status: Value('done')));

    final before = await database.select(database.backgroundJobs).get();
    final oldBefore = before.singleWhere((job) => job.id == oldJobId);
    final queuedBefore = before.singleWhere((job) => job.id == queuedJobId);
    await runLocalMigrations(repository);
    final after = await database.select(database.backgroundJobs).get();
    final oldAfter = after.singleWhere((job) => job.id == oldJobId);
    final queuedAfter = after.singleWhere((job) => job.id == queuedJobId);
    expect(oldAfter.payloadJson, isNot(oldBefore.payloadJson));
    expect(
      await testCrypto().decrypt(
        oldAfter.payloadJson.substring('ph2:'.length),
        aad:
            'pluris-haven:local-text:v2\u0000background_jobs\u0000$oldJobId\u0000payload_json',
      ),
      '{}',
    );
    expect(queuedAfter.payloadJson, queuedBefore.payloadJson);
    expect(queuedAfter.status, 'queued');
    expect(await repository.runQueuedImportJobs(), isTrue);
  });

  test('failed import job does not keep a purged member', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(
      const MemberDraft(displayName: 'Marker Zebra Quartz'),
    );
    final member = (await repository.watchMembers().first).single;
    final jobId = await repository.enqueueImportArchiveJob(
      jsonEncode({
        'format': 'pluris_haven.local_archive',
        'version': 99,
        'members': [
          {'id': member.id, 'display_name': 'Marker Zebra Quartz'},
        ],
      }),
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );

    expect(await repository.runBackgroundJob(jobId), isFalse);
    await repository.deleteMember(member.id);
    await repository.purgeMember(member.id);

    final job = await database.select(database.backgroundJobs).getSingle();
    expect(job.status, 'failed');
    expect(job.error, isNull);
    expect(
      await testCrypto().decrypt(
        job.payloadJson.substring('ph2:'.length),
        aad:
            'pluris-haven:local-text:v2\u0000background_jobs\u0000$jobId\u0000payload_json',
      ),
      '{}',
    );
  });

  test('startup clears the source of jobs that failed before the fix', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveNote(
      const NoteDraft(title: 'Private', body: 'failed source marker'),
    );
    final jobId = await repository.enqueueImportArchiveJob(
      await repository.buildLocalArchiveJson(),
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );
    await (database.update(
      database.backgroundJobs,
    )..where((job) => job.id.equals(jobId))).write(
      const BackgroundJobsCompanion(
        status: Value('failed'),
        error: Value('old error contains failed source marker'),
      ),
    );

    await runLocalMigrations(repository);

    final job = await database.select(database.backgroundJobs).getSingle();
    expect(job.error, isNull);
    expect(
      await testCrypto().decrypt(
        job.payloadJson.substring('ph2:'.length),
        aad:
            'pluris-haven:local-text:v2\u0000background_jobs\u0000$jobId\u0000payload_json',
      ),
      '{}',
    );
  });

  test('startup leaves an interrupted import available for retry', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await runLocalMigrations(repository);
    await repository.saveMember(
      const MemberDraft(displayName: 'Interrupted source marker'),
    );
    final jobId = await repository.enqueueImportArchiveJob(
      await repository.buildLocalArchiveJson(),
      strategy: ImportConflictStrategy.skip,
      source: ImportSource.plurisHavenArchive,
    );
    await (database.update(database.backgroundJobs)
          ..where((job) => job.id.equals(jobId)))
        .write(const BackgroundJobsCompanion(status: Value('running')));

    await runLocalMigrations(repository);

    final job = await database.select(database.backgroundJobs).getSingle();
    expect(job.status, 'running');
    expect(
      await testCrypto().decrypt(
        job.payloadJson.substring('ph2:'.length),
        aad:
            'pluris-haven:local-text:v2\u0000background_jobs\u0000$jobId\u0000payload_json',
      ),
      contains('Interrupted source marker'),
    );
    expect(await repository.runQueuedImportJobs(), isTrue);
    final completed = await database
        .select(database.backgroundJobs)
        .getSingle();
    expect(completed.status, 'done');
    expect(
      await testCrypto().decrypt(
        completed.payloadJson.substring('ph2:'.length),
        aad:
            'pluris-haven:local-text:v2\u0000background_jobs\u0000$jobId\u0000payload_json',
      ),
      '{}',
    );
  });
}
