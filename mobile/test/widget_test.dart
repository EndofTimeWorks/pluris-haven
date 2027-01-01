import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:drift/native.dart';
import 'package:pluris_haven/data/import/import_sources.dart';
import 'package:pluris_haven/data/import/import_preview.dart';
import 'package:pluris_haven/data/avatar/local_avatar_store.dart';
import 'package:pluris_haven/data/local/app_database.dart';
import 'package:pluris_haven/data/local/app_customization.dart'
    show defaultDashboardShortcutOrderIds;
import 'package:pluris_haven/data/local/haven_repository.dart';
import 'package:pluris_haven/data/notifications/notification_service.dart';
import 'package:pluris_haven/data/security/archive_encryption.dart';
import 'package:pluris_haven/data/security/haven_crypto.dart';
import 'package:pluris_haven/data/security/master_key_store.dart';
import 'package:pluris_haven/data/local_api/local_api_controller.dart';
import 'package:pluris_haven/features/app_lock_gate.dart';
import 'package:pluris_haven/features/home/home_page.dart';
import 'package:pluris_haven/l10n/app_localizations.dart';
import 'package:pluris_haven/main.dart';
import 'package:pluris_haven/platform/app_lock.dart';

import 'test_repository.dart';

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for the requested widget.');
}

const _testHomeSnapshot = HomeSnapshot(
  systemName: 'Local system',
  memberCount: 0,
  groupCount: 0,
  noteCount: 0,
  frontHistoryCount: 0,
  currentFrontLabel: null,
);

class _TrackingDatabase extends AppDatabase {
  _TrackingDatabase() : super(NativeDatabase.memory());

  var closed = false;

  @override
  Future<void> close() async {
    closed = true;
    await super.close();
  }
}

class _BootstrapListener implements LocalApiListener {
  _BootstrapListener(this.port);

  @override
  final int port;

  @override
  Future<void> start(int requestedPort) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets('keeps an extended grapheme in the system avatar label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SpDrawer(
          snapshot: const HomeSnapshot(
            systemName: '👩‍💻 River',
            memberCount: 0,
            groupCount: 0,
            noteCount: 0,
            frontHistoryCount: 0,
            currentFrontLabel: null,
          ),
          selected: SpSection.dashboard,
          onSelect: (_) {},
        ),
      ),
    );

    expect(find.text('👩‍💻'), findsOneWidget);
  });

  testWidgets('hides experimental friends from normal Alpha navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SpDrawer(
          snapshot: null,
          selected: SpSection.dashboard,
          onSelect: (_) {},
        ),
      ),
    );

    expect(find.text('Friends'), findsNothing);
    expect(
      dashboardShortcuts.any((shortcut) => shortcut.id == 'friends'),
      isFalse,
    );
  });

  testWidgets('states that general device sync is unavailable', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SyncPage(
            repository: FakeHavenRepository(_testHomeSnapshot),
            controller: null,
          ),
        ),
      ),
    );

    expect(find.text('Device sync is not available'), findsOneWidget);
    expect(find.text('unavailable'), findsOneWidget);
    expect(find.textContaining('not implemented'), findsNothing);
    expect(find.textContaining('unless sync is turned on'), findsNothing);
    expect(find.text('Friends'), findsNothing);
  });

  testWidgets('shows recovery guidance when local data initialization fails', (
    tester,
  ) async {
    await tester.pumpWidget(LocalMigrationFailureApp(onRetry: () {}));

    expect(find.text('Local data needs recovery'), findsOneWidget);
    expect(
      find.textContaining('Your data has not been replaced.'),
      findsOneWidget,
    );
  });

  testWidgets('reports a failed confirmed deletion instead of dropping it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => confirmDelete(
                context,
                title: 'Remove item',
                body: 'This should fail.',
                onDelete: () async => throw StateError('storage unavailable'),
              ),
              child: const Text('Remove item'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Remove item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(
      find.text('Could not complete that action. Try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('storage unavailable'), findsNothing);
  });

  testWidgets('shows migration failure after bootstrap closes its database', (
    tester,
  ) async {
    final database = _TrackingDatabase();
    var migrationsRun = false;
    var repositoryCreated = false;

    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () => database,
          loadCrypto: () async => testCrypto(),
          createRepository: (database, crypto) {
            repositoryCreated = true;
            return LocalHavenRepository(database, crypto: crypto);
          },
          runMigrations: (_) async {
            migrationsRun = true;
            throw StateError('migration failed');
          },
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(migrationsRun, isTrue);
    expect(repositoryCreated, isTrue);
    expect(database.closed, isTrue);
    expect(find.byType(LocalMigrationFailureApp), findsOneWidget);
    expect(find.byType(PlurisHavenApp), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shows recovery guidance when startup crypto is corrupt', (
    tester,
  ) async {
    var databaseOpens = 0;

    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () {
            databaseOpens++;
            return _TrackingDatabase();
          },
          loadCrypto: () async => throw const CorruptMasterKeyException(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(databaseOpens, 0);
    expect(find.byType(CorruptMasterKeyApp), findsOneWidget);
    expect(find.text('How to restore an encrypted archive'), findsOneWidget);
    await tester.tap(find.text('How to restore an encrypted archive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('On a fresh installation'), findsOneWidget);
    expect(find.textContaining('Keep this device'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('temporary key-store failure can retry without opening data', (
    tester,
  ) async {
    final databases = <_TrackingDatabase>[];
    var attempts = 0;
    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () {
            final database = _TrackingDatabase();
            databases.add(database);
            return database;
          },
          loadCrypto: () async {
            attempts++;
            if (attempts == 1) {
              throw PlatformException(code: 'keyring_locked');
            }
            return testCrypto();
          },
          runMigrations: (_) async {},
          retireLegacyLocalApi: (_) async {},
          startServices: (_, _) async {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(KeyStoreUnavailableApp), findsOneWidget);
    expect(databases, isEmpty);
    expect(find.textContaining('files have not been replaced'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(databases, hasLength(1));
    expect(find.byType(PlurisHavenApp), findsOneWidget);
    await databases.single.close();
  });

  testWidgets('retries local startup after a migration failure', (
    tester,
  ) async {
    final databases = <_TrackingDatabase>[];
    var attempts = 0;
    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () {
            final database = _TrackingDatabase();
            databases.add(database);
            return database;
          },
          loadCrypto: () async => testCrypto(),
          runMigrations: (_) async {
            attempts++;
            if (attempts == 1) throw StateError('temporarily unavailable');
          },
          retireLegacyLocalApi: (_) async {},
          startServices: (_, _) async {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(databases.single.closed, isTrue);
    expect(find.byType(LocalMigrationFailureApp), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(databases, hasLength(2));
    expect(databases.last.closed, isFalse);
    expect(find.byType(PlurisHavenApp), findsOneWidget);
    await databases.last.close();
  });

  testWidgets('retries a missing local key without clearing data', (
    tester,
  ) async {
    final databases = <_TrackingDatabase>[];
    var attempts = 0;
    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () {
            final database = _TrackingDatabase();
            databases.add(database);
            return database;
          },
          loadCrypto: () async {
            attempts++;
            if (attempts == 1) throw const MissingMasterKeyException();
            return testCrypto();
          },
          runMigrations: (_) async {},
          retireLegacyLocalApi: (_) async {},
          startServices: (_, _) async {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(databases, isEmpty);
    expect(find.text('Encryption key unavailable'), findsOneWidget);
    expect(
      find.textContaining('clearing storage may lose data'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(PlurisHavenApp), findsOneWidget);
    expect(databases, hasLength(1));
    expect(databases.last.closed, isFalse);
    await databases.last.close();
  });

  testWidgets('explains a stalled keyring without starting another key load', (
    tester,
  ) async {
    final pendingKey = Completer<HavenCrypto>();
    final database = _TrackingDatabase();
    var keyLoads = 0;
    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () => database,
          loadCrypto: () {
            keyLoads++;
            return pendingKey.future;
          },
          keyLoadWarningDelay: const Duration(seconds: 5),
          runMigrations: (_) async {},
          retireLegacyLocalApi: (_) async {},
          startServices: (_, _) async {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(WaitingForKeyApp), findsOneWidget);
    expect(find.text('Waiting for encryption key'), findsOneWidget);
    expect(find.textContaining('restart the app'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(keyLoads, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('retires a saved Local API enable choice during bootstrap', (
    tester,
  ) async {
    final database = _TrackingDatabase();
    final listeners = <_BootstrapListener>[];

    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () => database,
          loadCrypto: () async => testCrypto(),
          createRepository: (database, crypto) =>
              LocalHavenRepository(database, crypto: crypto),
          startServices: (_, _) async {},
          createLocalApi: (repository) => LocalApiController(
            repository,
            listenerFactory: (_, _) {
              final listener = _BootstrapListener(41123);
              listeners.add(listener);
              return listener;
            },
          ),
          runMigrations: (repository) async {
            await repository.database
                .into(repository.database.appPreferences)
                .insert(
                  AppPreferencesCompanion.insert(
                    key: 'local_api.enabled',
                    value: 'true',
                    updatedAt: DateTime.now().toUtc(),
                  ),
                );
          },
        ),
      ),
    );

    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));

    final preference = await (database.select(
      database.appPreferences,
    )..where((row) => row.key.equals('local_api.enabled'))).getSingle();
    expect(preference.value, 'false');
    expect(listeners, isEmpty);

    await database.close();
  });

  testWidgets('shows recovery after retiring a legacy Local API choice fails', (
    tester,
  ) async {
    final database = _TrackingDatabase();
    final listeners = <_BootstrapListener>[];
    var migrationsRun = false;
    var retirementAttempted = false;

    await tester.pumpWidget(
      BootstrapApp(
        dependencies: BootstrapDependencies(
          openDatabase: () => database,
          loadCrypto: () async => testCrypto(),
          createRepository: (database, crypto) =>
              LocalHavenRepository(database, crypto: crypto),
          createLocalApi: (repository) => LocalApiController(
            repository,
            listenerFactory: (_, _) {
              final listener = _BootstrapListener(41124);
              listeners.add(listener);
              return listener;
            },
          ),
          runMigrations: (_) async {
            migrationsRun = true;
          },
          retireLegacyLocalApi: (_) async {
            retirementAttempted = true;
            throw StateError('legacy Local API retirement failed');
          },
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(migrationsRun, isTrue);
    expect(retirementAttempted, isTrue);
    expect(database.closed, isTrue);
    expect(listeners, isEmpty);
    expect(find.byType(LocalMigrationFailureApp), findsOneWidget);
    expect(find.byType(PlurisHavenApp), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('colour picker returns an arbitrary selected colour', (
    tester,
  ) async {
    Color? selected;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FilledButton(
            onPressed: () async {
              selected = await showHavenColorPicker(
                tester.element(find.byType(FilledButton)),
                initialColor: Colors.purple,
              );
            },
            child: const Text('Open picker'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    final picker = tester.widget<ColorPicker>(find.byType(ColorPicker));
    picker.onColorChanged(const Color(0xFF12ABEF));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('apply-picked-colour-button')));
    await tester.pumpAndSettle();

    expect(selected, const Color(0xFF12ABEF));
  });

  testWidgets('app lock covers root navigator sheets after backgrounding', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AppLockGate(
          enabled: true,
          availability: () async => AppLockAvailability.available,
          authenticate: (_) async => AppLockAuthenticationResult.authenticated,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => const Text('Sensitive sheet'),
              ),
              child: const Text('Open sheet'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Sensitive sheet'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();

    expect(find.text('Sensitive sheet'), findsNothing);
    expect(find.text('Pluris Haven is locked'), findsOneWidget);
  });

  testWidgets('app lock stays closed when availability check fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppLockGate(
          enabled: true,
          availability: () async => AppLockAvailability.error,
          authenticate: (_) async => AppLockAuthenticationResult.authenticated,
          child: const Text('Protected content'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Protected content'), findsNothing);
    expect(find.text('Pluris Haven is locked'), findsOneWidget);
  });

  testWidgets('app lock stays closed when device credentials are unavailable', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppLockGate(
          enabled: true,
          availability: () async => AppLockAvailability.available,
          authenticate: (_) async => AppLockAuthenticationResult.unavailable,
          child: const Text('Protected content'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Protected content'), findsNothing);
    expect(find.text('Pluris Haven is locked'), findsOneWidget);
    expect(
      find.textContaining('Device authentication is unavailable'),
      findsOneWidget,
    );
  });

  testWidgets('reports unlocked state only after the lock gate is ready', (
    tester,
  ) async {
    final states = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppLockGate(
          enabled: false,
          ready: false,
          onUnlockedChanged: states.add,
          child: const Text('Protected content'),
        ),
      ),
    );
    await tester.pump();

    expect(states, [false]);
    expect(find.text('Protected content'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppLockGate(
          enabled: false,
          ready: true,
          onUnlockedChanged: states.add,
          child: const Text('Protected content'),
        ),
      ),
    );
    await tester.pump();

    expect(states.last, isTrue);
    expect(find.text('Protected content'), findsOneWidget);
  });

  testWidgets('offers a report action for legitimate rejected imports', (
    tester,
  ) async {
    var reports = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ImportProgressCard(
            status: 'The import exceeds the safety limit.',
            isActive: false,
            onReportIssue: () => reports += 1,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Report import issue'));

    expect(reports, 1);
  });

  testWidgets('shows the offline home dashboard', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Members'), findsWidgets);
    expect(find.text('Start here'), findsOneWidget);
    expect(find.text('Local system'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Front History'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Front History'), findsOneWidget);
    expect(find.text('App options'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('navigation chevrons are not announced', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SpNavigationEntry(
            item: const HomeNavigationItem(
              'Members',
              '2',
              SpSection.members,
              Icons.people,
            ),
            onTap: () {},
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(SpNavigationEntry)).label,
      isNot(contains('>')),
    );
    semantics.dispose();
  });

  testWidgets('first-run actions open member editor and local import', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    expect(find.text('Start here'), findsOneWidget);

    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('member-name-field')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import a file'));
    await tester.pumpAndSettle();
    expect(find.text('Import / Export'), findsWidgets);

    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Start here'), findsNothing);
  });

  testWidgets('first-run actions remain when dashboard shortcuts are hidden', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.setDashboardShortcutIds(const []);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    expect(find.text('Start here'), findsOneWidget);
    expect(find.text('Add member'), findsOneWidget);
    expect(find.text('Import a file'), findsOneWidget);
  });

  testWidgets('keeps the app locked until customization loads', (tester) async {
    var authenticationCalls = 0;
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
      emitCustomizationOnWatch: false,
    );
    addTearDown(repository.close);

    await tester.pumpWidget(
      PlurisHavenApp(
        repository: repository,
        appLockAvailability: () async => AppLockAvailability.available,
        appLockAuthenticate: (_) async {
          authenticationCalls++;
          return AppLockAuthenticationResult.authenticated;
        },
      ),
    );
    expect(find.text('Pluris Haven is locked'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
    expect(authenticationCalls, 0);

    repository.emitCustomization();
    await tester.pump();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(authenticationCalls, 0);
  });

  testWidgets('uses the shared automatic navigation without a fake menu tab', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.setVisualTheme(HavenVisualTheme.simplyPlural);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    expect(find.byIcon(Icons.analytics_outlined), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.byIcon(Icons.menu_rounded),
      ),
      findsNothing,
    );

    await tester.tap(find.byIcon(Icons.analytics_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Analytics'), findsOneWidget);
  });

  testWidgets('uses the selected navigation layout', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.setNavigationLayout(HavenNavigationLayout.bottom);
    await repository.setBottomNavigationShortcutIds(const ['notes']);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    final navigationBar = find.byType(NavigationBar);
    expect(
      find.descendant(
        of: navigationBar,
        matching: find.byIcon(Icons.sticky_note_2_rounded),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: navigationBar,
        matching: find.byIcon(Icons.people_alt_rounded),
      ),
      findsNothing,
    );

    await repository.setNavigationLayout(HavenNavigationLayout.drawer);
    await tester.pump();

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
  });

  testWidgets('applies the selected font family across the app theme', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.setFontFamily(HavenFontFamily.serif);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.darkTheme?.textTheme.bodyMedium?.fontFamily, 'serif');
  });

  testWidgets('keeps the current front readable in light theme', (
    tester,
  ) async {
    final theme = ThemeData.light();
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CurrentFrontEntry(
            snapshot: const HomeSnapshot(
              systemName: 'Local system',
              memberCount: 0,
              groupCount: 0,
              noteCount: 0,
              frontHistoryCount: 0,
              currentFrontLabel: null,
            ),
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<Text>(find.text('None')).style?.color,
      theme.colorScheme.onSurface,
    );
  });

  testWidgets('sets and clears a custom front from the home screen', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make current front').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('custom-front-label-field')),
      'blurry co-con',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('make-custom-front-current-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('make-custom-front-current-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace current front').last);
    await tester.pumpAndSettle();

    expect(find.text('blurry co-con'), findsWidgets);
    expect(find.text('fronting'), findsOneWidget);
    expect(find.textContaining('started'), findsOneWidget);
    expect(repository._notificationEvents, hasLength(1));
    expect(repository._notificationEvents.first.kind, 'front');
    expect(repository._notificationEvents.first.title, 'Front changed');
    expect(
      repository._notificationEvents.first.body,
      'Set blurry co-con as front',
    );

    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('End all current fronts').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('End all current fronts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository._notificationEvents, hasLength(1));

    await tester.tap(find.text('End all current fronts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End all current fronts').last);
    await tester.pumpAndSettle();

    expect(find.text('None'), findsOneWidget);
    expect(find.text('none'), findsOneWidget);
    expect(find.textContaining('ended'), findsOneWidget);
    expect(repository._notificationEvents, hasLength(2));
    expect(repository._notificationEvents.first.title, 'Front cleared');
  });

  testWidgets('edits and deletes front history entries', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.setCustomFront('blurry co-con');

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('blurry co-con').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('front-status-note-field')),
      'felt blurry after lunch',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-front-status-note-button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('felt blurry after lunch'), findsOneWidget);
    expect(
      repository._frontHistory.single.statusNote,
      'felt blurry after lunch',
    );

    await tester.enterText(
      find.byKey(const ValueKey('front-history-search-field')),
      'lunch',
    );
    await tester.pumpAndSettle();
    expect(find.text('felt blurry after lunch'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('front-history-search-field')),
      'no match',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching fronts'), findsOneWidget);

    await Scrollable.ensureVisible(
      tester.element(find.text('Clear filters')),
      alignment: 0.2,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('blurry co-con').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository._frontHistory, isEmpty);
    expect(find.text('No front history yet'), findsOneWidget);
  });

  testWidgets('edits a front history date before 2000', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FrontHistoryEditorSheet(
            repository: repository,
            entry: FrontHistoryEntry(
              id: 'old-front',
              label: 'Old entry',
              startedAt: DateTime(1998, 5, 4, 9),
              endedAt: DateTime(1998, 5, 4, 10),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Started').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('front history labels loaded and total counts separately', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 99,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.setCustomFront('Away');
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();
    expect(find.text('1 shown, 1 loaded of 100 total'), findsOneWidget);
    expect(find.text('Load older fronts'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('front-history-search-field')),
      'no match',
    );
    await tester.pumpAndSettle();
    expect(find.text('0 shown, 1 loaded of 100 total'), findsOneWidget);
    expect(
      find.text(
        'No matches in the loaded history. Load older fronts to search more entries.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('search keeps its accessible name after typing', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('front-history-search-field'));
    await tester.enterText(search, 'Kai');
    await tester.pumpAndSettle();
    expect(tester.getSemantics(search).label, contains('Search front history'));
    semantics.dispose();
  });

  testWidgets('adds a completed front history interval', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.text('Add entry')),
      alignment: 0.2,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add entry'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('front-history-label-field')),
      'Blurry',
    );
    await tester.enterText(
      find.byKey(const ValueKey('front-history-note-field')),
      'Retrospective entry',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-front-history-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-front-history-button')));
    await tester.pumpAndSettle();

    expect(find.text('Blurry'), findsOneWidget);
    expect(find.text('Retrospective entry'), findsOneWidget);
    expect(repository._frontHistory.single.isActive, isFalse);
  });

  testWidgets('editing an active front leaves its end unset', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.setCustomFront('Away');
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Away').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit entry'));
    await tester.pumpAndSettle();
    expect(find.text('active'), findsWidgets);
    await tester.enterText(
      find.byKey(const ValueKey('front-history-note-field')),
      'Still fronting',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-front-history-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-front-history-button')));
    await tester.pumpAndSettle();
    expect(repository._frontHistory.single.isActive, isTrue);
    expect(repository._frontHistory.single.statusNote, 'Still fronting');
  });

  testWidgets('saves applies and deletes custom and named fronts', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDashboardFrontHistory(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('custom-front-label-field')),
      'Asleep',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-custom-front-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-custom-front-button')));
    await tester.pumpAndSettle();

    expect(find.text('Saved fronts'), findsOneWidget);
    expect(find.text('Asleep'), findsWidgets);
    expect(repository._namedFronts.single.customLabel, 'Asleep');
    expect(
      repository._namedFrontMembers[repository._namedFronts.single.id],
      isEmpty,
    );

    await tester.enterText(
      find.byKey(const ValueKey('saved-front-search-field')),
      'asle',
    );
    await tester.pumpAndSettle();
    expect(find.text('Asleep'), findsWidgets);
    await tester.enterText(
      find.byKey(const ValueKey('saved-front-search-field')),
      'missing',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching saved fronts'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('saved-front-search-field')),
      '',
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('front-member-search-field')),
      'riv',
    );
    await tester.pumpAndSettle();
    expect(find.text('River'), findsOneWidget);
    expect(find.text('Sage'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('front-member-search-field')),
      '',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('River'));
    await tester.tap(find.text('Sage'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('save-selected-named-front-button')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('named-front-name-field')),
      'River + Sage',
    );
    await tester.tap(
      find.byKey(const ValueKey('confirm-save-named-front-button')),
    );
    await tester.pumpAndSettle();

    expect(repository._namedFronts.length, 2);
    final combo = repository._namedFronts.singleWhere(
      (front) => front.name == 'River + Sage',
    );
    expect(repository._namedFrontMembers[combo.id], [
      'fake-member-1',
      'fake-member-2',
    ]);

    await tester.ensureVisible(find.text('River + Sage'));
    await tester.tap(
      find.byKey(
        ValueKey('front-action-button-dashboard-named-front-${combo.id}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository._snapshot.currentFrontText, 'River, Sage');
    expect(
      repository._notificationEvents.single.body,
      'Set River, Sage as front',
    );
    expect(
      tester.getSemantics(find.byType(CurrentFrontEntry)).label,
      contains('River, Sage'),
    );
    expect(find.bySemanticsLabel('River is fronting.'), findsNothing);
    expect(find.bySemanticsLabel('Sage is fronting.'), findsNothing);

    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete front Asleep'), findsWidgets);
    await tester.ensureVisible(find.byTooltip('Delete front Asleep').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete front Asleep').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repository._namedFronts.length, 1);
  });

  testWidgets('front picker keeps current fronters when adding a member', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Wren'));
    await repository.setFrontMembers(['fake-member-1']);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'River'))
          .selected,
      isTrue,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Wren'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('add-selected-members-front-button')),
    );
    await tester.pumpAndSettle();

    expect(repository._currentFrontMemberIds, [
      'fake-member-1',
      'fake-member-2',
    ]);
    expect(
      repository._notificationEvents.single.body,
      'Set River, Wren as front',
    );
  });

  testWidgets('front picker keeps its actions visible in a large system', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    for (var index = 0; index < 100; index++) {
      await repository.saveMember(MemberDraft(displayName: 'Member $index'));
    }
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    final action = find.byKey(
      const ValueKey('set-selected-members-front-button'),
    );
    expect(action, findsOneWidget);
    final initialPosition = tester.getTopLeft(action);
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(action), initialPosition);
    expect(tester.takeException(), isNull);
  });

  testWidgets('front picker leaves members visible at double text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    final bar = find.byKey(const ValueKey('front-selection-bar'));
    expect(tester.getSize(bar).height, lessThan(190));
    expect(
      tester.getBottomLeft(find.widgetWithText(FilterChip, 'River')).dy,
      lessThan(tester.getTopLeft(bar).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('fronting member filter uses IDs for duplicate names', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await repository.setFrontMembers(['fake-member-2']);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.tap(find.widgetWithText(FilterChip, 'Fronting'));
    await tester.pumpAndSettle();

    final tiles = tester.widgetList<MemberListTile>(
      find.byType(MemberListTile),
    );
    expect(tiles.map((tile) => tile.member.id), ['fake-member-2']);
    expect(find.byTooltip("End Kai's front"), findsOneWidget);

    await repository.setFrontMembers(['fake-member-1']);
    await tester.pumpAndSettle();
    final updatedTiles = tester.widgetList<MemberListTile>(
      find.byType(MemberListTile),
    );
    expect(updatedTiles.map((tile) => tile.member.id), ['fake-member-1']);
  });

  testWidgets('member name sort leaves saved order intact', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'Wren'));
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');

    List<String> visibleNames() => tester
        .widgetList<MemberListTile>(find.byType(MemberListTile))
        .map((tile) => tile.member.displayName)
        .toList();

    expect(visibleNames(), ['Wren', 'Kai']);
    await tester.tap(find.text('Saved order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name A–Z').last);
    await tester.pumpAndSettle();
    expect(visibleNames(), ['Kai', 'Wren']);

    await tester.tap(find.text('Name A–Z').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved order').last);
    await tester.pumpAndSettle();
    expect(visibleNames(), ['Wren', 'Kai']);
  });

  testWidgets('front picker ends one member without ending a cofronter', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));
    await repository.setFrontMembers(['fake-member-1', 'fake-member-2']);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('end-front-fake-member-1')));
    await tester.pumpAndSettle();
    expect(repository._currentFrontMemberIds, hasLength(2));
    await tester.tap(find.text("End River's front").last);
    await tester.pumpAndSettle();
    expect(repository._currentFrontMemberIds, ['fake-member-2']);
    expect(
      find.byKey(const ValueKey('end-front-fake-member-2')),
      findsOneWidget,
    );
  });

  testWidgets('member list and profile end only the selected active front', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));
    await repository.setFrontMembers(['fake-member-1', 'fake-member-2']);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');

    await tester.tap(
      find.byKey(const ValueKey('end-front-member-fake-member-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text("End River's front"), findsWidgets);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(repository._currentFrontMemberIds, [
      'fake-member-1',
      'fake-member-2',
    ]);

    await tester.tap(
      find.byKey(const ValueKey('end-front-member-fake-member-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("End River's front").last);
    await tester.pumpAndSettle();
    expect(repository._currentFrontMemberIds, ['fake-member-2']);
    expect(
      find.byKey(const ValueKey('end-front-member-fake-member-1')),
      findsNothing,
    );

    await tester.tap(find.text('Sage').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('profile-end-front-fake-member-2')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('profile-end-front-fake-member-2')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("End Sage's front").last);
    await tester.pumpAndSettle();
    expect(repository._currentFrontMemberIds, isEmpty);
  });

  testWidgets('saved-front actions use IDs only for duplicate names', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    final now = DateTime.utc(2026, 10, 26);
    for (final id in ['away-1', 'away-2']) {
      await repository.saveNamedFront(
        NamedFront(
          id: id,
          systemId: localSystemId,
          name: 'Away',
          customLabel: 'Away',
          createdAt: now,
          updatedAt: now,
        ),
        const [],
      );
    }
    await repository.saveNamedFront(
      NamedFront(
        id: 'asleep',
        systemId: localSystemId,
        name: 'Asleep',
        customLabel: 'Asleep',
        createdAt: now,
        updatedAt: now,
      ),
      const [],
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom fronts');

    expect(find.byTooltip('Edit front Asleep'), findsOneWidget);
    expect(
      find.byTooltip(RegExp(r'^Edit front Away \([^)]+\)$')),
      findsNWidgets(2),
    );
  });

  testWidgets('manages custom fronts as saved front states', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom fronts'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('add-custom-front-page-button')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('custom-front-page-color-field')),
      'not a colour',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-front-page-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.text('Use 6 hex digits, like #F2C75C.'), findsOneWidget);
    expect(repository._namedFronts, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('custom-front-page-name-field')),
      'Asleep',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-front-page-color-field')),
      '#ABCDEF',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-front-page-description-field')),
      'Resting',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-front-page-button')),
    );
    await tester.pumpAndSettle();

    expect(repository._namedFronts.single.customLabel, 'Asleep');
    expect(repository._namedFronts.single.colorHex, '#ABCDEF');
    expect(
      repository._namedFrontMembers[repository._namedFronts.single.id],
      isEmpty,
    );
    expect(find.text('Asleep'), findsWidgets);

    expect(find.byTooltip('Edit front Asleep'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit front Asleep'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-front-page-name-field')),
      'Away',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-front-page-button')),
    );
    await tester.pumpAndSettle();

    expect(repository._namedFronts.single.customLabel, 'Away');
    expect(find.text('Away'), findsWidgets);

    final frontActionKey = 'named-front-${repository._namedFronts.single.id}';
    await tester.tap(
      find.byKey(ValueKey('front-action-replace-$frontActionKey')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('This ends other active member fronts. Continue?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository._snapshot.currentFrontLabel, isNull);
    await tester.tap(
      find.byKey(ValueKey('front-action-replace-$frontActionKey')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace current front').last);
    await tester.pumpAndSettle();
    expect(repository._snapshot.currentFrontText, 'Away');
    expect(repository._customization.frontAction, HavenFrontAction.add);

    expect(find.byTooltip('Delete front Away'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete front Away'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repository._namedFronts, isEmpty);
    expect(repository._frontHistory.first.label, 'Away');
    expect(repository._frontHistory.first.isActive, isTrue);

    await openDrawerSection(tester, 'Dashboard');
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();
    final activeFrontId = repository._frontHistory.first.id;
    expect(
      find.byKey(ValueKey('end-custom-front-$activeFrontId')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(ValueKey('end-custom-front-$activeFrontId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text("End Away's front").last);
    await tester.pumpAndSettle();
    expect(repository._frontHistory.first.isActive, isFalse);
    expect(repository._frontHistory.first.label, 'Away');
    expect(repository._snapshot.currentFrontLabel, isNull);
  });

  testWidgets('shows local analytics from front history', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.setCustomFront('Asleep');
    await repository.clearCurrentFront();
    await repository.setCustomFront('Away');
    await repository.clearCurrentFront();

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Analytics');
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(find.text('Summed front time'), findsOneWidget);
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Top fronts'), findsOneWidget);
    expect(find.text('Asleep'), findsWidgets);
    expect(find.text('Away'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Hour of day'), 220);
    expect(find.text('Hour of day'), findsOneWidget);
  });

  testWidgets('overlapping fronts explain summed analytics time', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    final end = DateTime.now().subtract(const Duration(hours: 1));
    final start = end.subtract(const Duration(hours: 1));
    repository._frontHistory = [
      FrontHistoryEntry(
        id: 'river-front',
        label: 'River',
        startedAt: start,
        endedAt: end,
      ),
      FrontHistoryEntry(
        id: 'wren-front',
        label: 'Wren',
        startedAt: start,
        endedAt: end,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AnalyticsPage(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2h'), findsOneWidget);
    expect(find.text('Summed front time'), findsOneWidget);
    expect(
      find.text('Overlapping front sessions are counted separately.'),
      findsOneWidget,
    );
  });

  testWidgets('hour chart shows its value scale on a phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository._frontHistory = [
      FrontHistoryEntry(
        id: 'river-front',
        label: 'River',
        startedAt: DateTime(2025, 1, 1, 10),
        endedAt: DateTime(2025, 1, 1, 11),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AnalyticsPage(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('hour-chart-maximum')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('hour-chart-maximum')),
    );

    expect(find.text('1h'), findsWidgets);
    expect(find.text('0m'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('summed front time copy resolves for UK and US English', () {
    for (final locale in const [Locale('en', 'GB'), Locale('en', 'US')]) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.totalFrontTimeLabel, 'Summed front time');
      expect(
        l10n.summedFrontTimeExplanation,
        'Overlapping front sessions are counted separately.',
      );
    }
  });

  testWidgets('top-front bars do not announce a second relative value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    final end = DateTime.now().subtract(const Duration(hours: 1));
    repository._frontHistory = [
      FrontHistoryEntry(
        id: 'river-front',
        label: 'River',
        startedAt: end.subtract(const Duration(hours: 1)),
        endedAt: end,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AnalyticsPage(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Top fronts'));

    final progress = tester.getSemantics(
      find.byType(LinearProgressIndicator).first,
    );
    final value = progress.getSemanticsData().value;
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
    expect(value, isEmpty);
  });

  testWidgets('keeps zero-length completed fronts finite in analytics', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 1,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    final instant = DateTime.now();
    repository._frontHistory = [
      FrontHistoryEntry(
        id: 'zero-duration',
        label: 'Brief front',
        startedAt: instant,
        endedAt: instant,
        memberIds: const [],
      ),
    ];

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Analytics');
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(find.text('Brief front'), findsOneWidget);
    expect(find.textContaining('NaN'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a load failure instead of an empty members state', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository.membersWatchOverride = Stream<List<MemberSummary>>.error(
      StateError('database busy'),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.pumpAndSettle();

    expect(find.text('Could not load your data'), findsOneWidget);
    expect(find.text('No members saved locally'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('removed filter never presents active members as restorable', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository.seedMember(
      const MemberSummary(id: 'active-member', displayName: 'Kai'),
    );
    final removedMembersGate = Completer<void>();
    repository.deletedMembersWatchGate = removedMembersGate;

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.pumpAndSettle();
    expect(find.text('Kai'), findsOneWidget);

    await tester.tap(find.text('Removed'));
    await tester.pump();
    expect(find.text('Kai'), findsNothing);

    removedMembersGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No members to restore'), findsOneWidget);
  });

  testWidgets('member purge explains retained copies before erasing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository.seedMember(
      const MemberSummary(id: 'removed-member', displayName: 'Iris'),
    );
    await repository.deleteMember('removed-member');

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.ensureVisible(find.text('Removed'));
    await tester.tap(find.text('Removed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Member actions for Iris'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase profile'));
    await tester.pumpAndSettle();

    expect(find.text('Erase member profile?'), findsOneWidget);
    expect(
      find.textContaining('Saved backups and retained import sources'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Erase profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Iris'), findsOneWidget);
  });

  testWidgets('avatar drafts are removed on discard and kept on save', (
    tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('member-draft-avatar-');
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    final avatarStore = LocalAvatarStore(
      keyStore: HavenMasterKeyStore(
        storage: _WidgetSecureValueStore(),
        provisioningStore: _WidgetProvisioningStore(),
      ),
      rootDirectory: () async => root,
    );
    final picked = File('${root.path}/picked.png');
    final imageBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
    );
    picked.writeAsBytesSync(imageBytes);
    final channel = const MethodChannel(
      'works.endoftime.plurishaven/file_dialog',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => [
        {
          'name': 'picked.png',
          'path': picked.path,
          'size': picked.lengthSync(),
        },
      ],
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AddMemberSheet(
                      repository: repository,
                      avatarStore: avatarStore,
                    ),
                  ),
                  child: const Text('Open editor'),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => SystemProfileEditorSheet(
                      snapshot: _testHomeSnapshot,
                      repository: repository,
                      avatarStore: avatarStore,
                    ),
                  ),
                  child: const Text('Open system editor'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('pick-member-avatar-button')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(root.listSync().whereType<File>(), hasLength(1));

    await tester.runAsync(() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard changes'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    });
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(AddMemberSheet), findsNothing);
    expect(find.text('Open editor'), findsOneWidget);
    expect(root.listSync(), isEmpty);

    picked.writeAsBytesSync(imageBytes);
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('pick-member-avatar-button')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Iris',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();
    final saved = await repository.watchMembers().first;
    expect(saved.single.avatarUrl, startsWith('local-avatar:'));
    final fileName = saved.single.avatarUrl!.substring('local-avatar:'.length);
    expect(File('${root.path}/$fileName').existsSync(), isTrue);

    picked.writeAsBytesSync(imageBytes);
    await tester.tap(find.text('Open system editor'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Choose image'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(root.listSync().whereType<File>(), hasLength(2));
    await tester.runAsync(() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byType(SystemProfileEditorSheet), findsNothing);
    expect(root.listSync().whereType<File>(), hasLength(1));
    expect(File('${root.path}/$fileName').existsSync(), isTrue);
  });

  testWidgets('opens a familiar section from the dashboard', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();

    expect(find.text('Search members'), findsOneWidget);
    expect(find.text('No members saved locally'), findsOneWidget);

    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Iris',
    );
    await tester.enterText(
      find.byKey(const ValueKey('member-pronouns-field')),
      'she/they',
    );
    await tester.enterText(
      find.byKey(const ValueKey('member-color-hex-field')),
      '#12abef',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();

    expect(find.text('Iris'), findsOneWidget);
    expect(find.text('she/they'), findsOneWidget);
    expect(repository._members.single.colorHex, '#12ABEF');

    await tester.enterText(find.byType(TextField).first, 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching members'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'iris');
    await tester.pumpAndSettle();
    expect(find.text('Iris'), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make current front'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace current front').last);
    await tester.pumpAndSettle();

    expect(repository._snapshot.currentFrontText, 'Iris');
    expect(repository._snapshot.frontHistoryCount, 1);
    expect(repository._notificationEvents.single.body, 'Set Iris as front');
  });

  testWidgets('member editor keeps invalid and unsaved drafts visible', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();
    expect(find.text('Name is required.'), findsOneWidget);
    expect(repository._members, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Kai',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('member-name-field')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(repository._members.single.displayName, 'Kai');
  });

  testWidgets(
    'member editor warns on duplicate names and rejects hidden controls',
    (tester) async {
      final repository = FakeHavenRepository(_testHomeSnapshot);
      addTearDown(repository.close);
      await repository.saveMember(const MemberDraft(displayName: 'Kai'));
      await tester.pumpWidget(PlurisHavenApp(repository: repository));
      await tester.pump();
      await openDrawerSection(tester, 'Members');
      await tester.tap(find.text('Add member'));
      await tester.pumpAndSettle();

      final nameField = find.byKey(const ValueKey('member-name-field'));
      final saveButton = find.byKey(const ValueKey('save-member-button'));
      await tester.enterText(nameField, 'Ka\u200Bi');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Remove invisible or directional control characters from the name.',
        ),
        findsOneWidget,
      );
      expect(repository._members, hasLength(1));

      await tester.enterText(nameField, 'Kai ');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Member name already in use'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(repository._members, hasLength(1));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save anyway'));
      await tester.pumpAndSettle();
      expect(repository._members, hasLength(2));
      expect(
        find.byTooltip(RegExp(r'^Member actions for Kai \(')),
        findsNWidgets(2),
      );
    },
  );

  testWidgets('notification events have separate read actions', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.recordNotificationEvent(
      const NotificationEventDraft(
        kind: 'front',
        title: 'Front changed',
        body: 'Kai is fronting.',
      ),
    );
    await repository.recordNotificationEvent(
      const NotificationEventDraft(
        kind: 'reminder',
        title: 'Medication',
        body: 'Take with water.',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: NotificationHistoryPage(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp(r'^Medication\. Take with water\.')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Front changed\. Kai is fronting\.')),
      findsOneWidget,
    );
    expect(find.byTooltip('Mark Medication as read'), findsOneWidget);
    await tester.tap(find.byTooltip('Mark Medication as read'));
    await tester.pumpAndSettle();
    expect(repository._notificationEvents.first.isUnread, isFalse);
    expect(repository._notificationEvents.last.isUnread, isTrue);
    expect(find.byTooltip('Mark Medication as read'), findsNothing);
    expect(find.byTooltip('Mark Front changed as read'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('archives restores edits and deletes members', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Iris',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.text('Iris'), findsOneWidget);
    expect(find.text('no pronouns - archived'), findsOneWidget);
    expect(find.text('Iris moved to Archived.'), findsOneWidget);
    expect(repository._snapshot.memberCount, 0);

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    expect(repository._snapshot.memberCount, 1);
    expect(find.text('Iris restored to active members.'), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Iris edited',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();

    expect(find.text('Iris edited'), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove member'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Their current front will end.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Remove member'));
    await tester.pumpAndSettle();

    expect(find.text('Iris edited'), findsNothing);
    expect(find.text('No members saved locally'), findsOneWidget);

    await tester.tap(find.text('Removed'));
    await tester.pumpAndSettle();
    expect(find.text('Iris edited'), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    expect(find.text('Iris edited'), findsNothing);
    expect(
      find.text('Iris edited restored to active members.'),
      findsOneWidget,
    );
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Iris edited'), findsOneWidget);
  });

  testWidgets('opens member profile details and actions', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveGroup(const GroupDraft(name: 'Subsystem A'));
    await repository.saveMember(
      const MemberDraft(
        displayName: 'River',
        pronouns: 'they/them',
        colorHex: '#62D6B8',
        birthday: '02-03',
        emoji: 'R',
        privacy: 'trusted',
        description: 'Protector and organizer.',
        avatarUrl: 'local-avatar:river.png',
        pluralKitId: 'abcde',
        folderId: 'fake-group-1',
        groupIds: ['fake-group-1', 'fake-group-2'],
      ),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Members');
    await tester.tap(find.text('River'));
    await tester.pumpAndSettle();

    expect(find.text('Protector and organizer.'), findsOneWidget);
    expect(find.text('they/them'), findsWidgets);
    expect(find.text('02-03'), findsOneWidget);
    expect(find.text('trusted'), findsWidgets);
    expect(find.text('abcde'), findsOneWidget);
    expect(find.text('#62D6B8'), findsOneWidget);
    expect(find.text('Caretakers, Subsystem A'), findsOneWidget);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Make current front'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Make current front'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace current front').last);
    await tester.pumpAndSettle();

    expect(repository._snapshot.currentFrontText, 'River');
    expect(repository._notificationEvents, hasLength(1));
    expect(repository._notificationEvents.single.body, 'Set River as front');
  });

  testWidgets('duplicates a member profile into the editor', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveMember(
      const MemberDraft(
        displayName: 'River',
        pronouns: 'they/them',
        colorHex: '#62D6B8',
        birthday: '02-03',
        emoji: 'R',
        privacy: 'trusted',
        description: 'Protector and organizer.',
        avatarUrl: 'local-avatar:river.png',
        pluralKitId: 'abcde',
        folderId: 'fake-group-1',
        groupIds: ['fake-group-1'],
      ),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Members');
    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('member-name-field')))
          .controller!
          .text,
      'River copy',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('member-pronouns-field')),
          )
          .controller!
          .text,
      'they/them',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('member-pluralkit-field')),
          )
          .controller!
          .text,
      isEmpty,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();

    expect(repository._members, hasLength(2));
    final duplicate = repository._members.last;
    expect(duplicate.displayName, 'River copy');
    expect(duplicate.colorHex, '#62D6B8');
    expect(duplicate.avatarUrl, 'local-avatar:river.png');
    expect(duplicate.pluralKitId, isNull);
    expect(duplicate.groupIds, ['fake-group-1']);
  });

  testWidgets('creates and assigns tags from a member profile', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveMember(const MemberDraft(displayName: 'River'));

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Members');
    await tester.tap(find.text('River'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Member tags'));
    await tester.tap(find.text('Member tags'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('member-tag-name-field')),
      'Protector',
    );
    await tester.enterText(
      find.byKey(const ValueKey('member-tag-color-field')),
      '#80ffaa',
    );
    await tester.tap(find.byKey(const ValueKey('create-member-tag-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-member-tags-button')));
    await tester.pumpAndSettle();

    expect(find.text('Protector'), findsOneWidget);
    expect(repository._tags.single.colorHex, '#80FFAA');
    expect(repository._memberTagIds[repository._members.single.id], [
      repository._tags.single.id,
    ]);

    await tester.tap(find.text('Member tags'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Protector'))
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('save-member-tags-button')));
    await tester.pumpAndSettle();
    expect(repository._memberTagIds[repository._members.single.id], [
      repository._tags.single.id,
    ]);

    await tester.tap(find.text('Member tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Protector'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Discard changes'));
    await tester.pumpAndSettle();
    expect(repository._memberTagIds[repository._members.single.id], [
      repository._tags.single.id,
    ]);

    await tester.tap(find.text('Member tags'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(FilterChip, 'Protector'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete tag Protector?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository._tags, hasLength(1));
  });

  testWidgets('saving tags keeps a typed new tag', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.tap(find.text('River'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Member tags'));
    await tester.tap(find.text('Member tags'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('member-tag-name-field')),
      'Planner',
    );
    await tester.tap(find.byKey(const ValueKey('save-member-tags-button')));
    await tester.pumpAndSettle();

    expect(repository._tags.single.name, 'Planner');
    expect(repository._memberTagIds[repository._members.single.id], [
      repository._tags.single.id,
    ]);
  });

  testWidgets('assigns multiple groups from the member editor', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveGroup(const GroupDraft(name: 'Subsystem A'));

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Members');
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('member-name-field')),
      'Iris',
    );
    await tester.ensureVisible(find.widgetWithText(FilterChip, 'Caretakers'));
    await tester.tap(find.widgetWithText(FilterChip, 'Caretakers'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilterChip, 'Subsystem A'));
    await tester.tap(find.widgetWithText(FilterChip, 'Subsystem A'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();

    expect(repository._members.single.folderId, 'fake-group-1');
    expect(repository._members.single.groupIds, [
      'fake-group-1',
      'fake-group-2',
    ]);
  });

  testWidgets('member editor selects and keeps its saved primary group', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveMember(
      const MemberDraft(
        displayName: 'Iris',
        folderId: 'fake-group-1',
        groupIds: ['fake-group-1'],
      ),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    final primary = tester.widget<DropdownButtonFormField<String?>>(
      find.byKey(const ValueKey('member-primary-group-field')),
    );
    expect(primary.initialValue, 'fake-group-1');
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();
    expect(repository._members.single.folderId, 'fake-group-1');
    expect(repository._members.single.groupIds, ['fake-group-1']);
  });

  testWidgets('member editor keeps an unresolved imported group reference', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveMember(
      const MemberDraft(
        displayName: 'Iris',
        folderId: 'imported-group',
        groupIds: ['imported-group'],
      ),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Members');
    await tester.tap(find.byTooltip(RegExp(r'^Member actions for ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Unknown group (saved reference)'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-member-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-member-button')));
    await tester.pumpAndSettle();
    expect(repository._members.single.folderId, 'imported-group');
    expect(repository._members.single.groupIds, ['imported-group']);
  });

  testWidgets('opens local useful links and how-to guides', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Useful Links');

    expect(find.text('Import from Simply Plural'), findsOneWidget);
    expect(find.text('Back up local data'), findsOneWidget);
    await tester.scrollUntilVisible(find.text("What's new"), 180);
    expect(find.text("What's new"), findsOneWidget);
    expect(find.text('APK releases'), findsOneWidget);

    await tester.tap(find.text('How-to guides'));
    await tester.pumpAndSettle();

    expect(find.text('How-tos'), findsWidgets);
    expect(find.text('Track a front'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save custom fronts'), 220);
    expect(find.text('Save custom fronts'), findsOneWidget);
  });

  testWidgets('shows clickable project and optional support details', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'About');

    final darkLogo = tester.widget<Image>(
      find.byKey(const ValueKey('about-brand-logo')),
    );
    expect(
      ((darkLogo.image as ResizeImage).imageProvider as AssetImage).assetName,
      'assets/brand/pluris_haven_alternate_dark.png',
    );
    await repository.setThemeMode(HavenThemeMode.light);
    await tester.pumpAndSettle();
    final lightLogo = tester.widget<Image>(
      find.byKey(const ValueKey('about-brand-logo')),
    );
    expect(
      ((lightLogo.image as ResizeImage).imageProvider as AssetImage).assetName,
      'assets/brand/pluris_haven_icon.png',
    );

    expect(
      find.text('Offline-first system, identity, and journaling tools.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Made by systems. Welcoming systems, collectives, individuals, '
        'and anyone who finds these tools useful.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Local archives and supported app imports'),
      findsOneWidget,
    );
    expect(find.text('github.com/EndofTimeWorks/pluris-haven'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Optional support'), 220);
    expect(find.text('Optional support'), findsOneWidget);
    expect(find.text('GitHub Sponsors'), findsOneWidget);
    expect(find.text('patreon.com/EndofTimeWorks'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('Copy Monero address'), 220);
    expect(find.byTooltip('Copy Monero address'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('copy-monero-address-button')),
    );
    await tester.pump();
    final copyButton = find
        .byKey(const ValueKey('copy-monero-address-button'))
        .hitTestable();
    expect(copyButton, findsOneWidget);
    await tester.tap(copyButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Monero address copied'), findsOneWidget);
  });

  testWidgets('opens local account and privacy status pages', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 2,
        groupCount: 1,
        noteCount: 3,
        frontHistoryCount: 4,
        currentFrontLabel: 'River',
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Account Settings');
    expect(
      find.text('Server accounts are unavailable in this app session.'),
      findsNothing,
    );
    expect(find.text('Member name encryption'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit system profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('system-name-field')),
      'Night Garden',
    );
    await tester.enterText(
      find.byKey(const ValueKey('system-color-field')),
      '#12AB34',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Description'),
      'A local system profile.',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-system-profile-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-system-profile-button')));
    await tester.pumpAndSettle();

    expect(find.text('Night Garden'), findsOneWidget);
    expect(find.text('A local system profile.'), findsOneWidget);

    await openDrawerSection(tester, 'Privacy buckets');
    expect(find.text('No privacy buckets'), findsOneWidget);
    expect(find.text('Custom fields privacy'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('add-privacy-bucket-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('privacy-bucket-name-field')),
      'Trusted',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-privacy-bucket-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-privacy-bucket-button')));
    await tester.pumpAndSettle();
    expect(find.text('Trusted'), findsOneWidget);
    expect(
      find.textContaining(
        'Buckets do not change the separate Privacy field on member profiles',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Edit privacy bucket Trusted'));
    await tester.pumpAndSettle();
    expect(find.text('Edit privacy bucket'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Description'),
      'People I trust',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-privacy-bucket-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-privacy-bucket-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('People I trust'), findsOneWidget);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    final drawer = find.byType(Drawer);
    expect(
      find.descendant(of: drawer, matching: find.text('Tokens')),
      findsNothing,
    );
    final userReport = find.descendant(
      of: drawer,
      matching: find.text('User Report'),
    );
    await tester.scrollUntilVisible(
      userReport,
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(userReport.last);
    await tester.pumpAndSettle();
    expect(find.text('User Report'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Copy report'), findsOneWidget);
    final report = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .map((text) => text.data)
        .firstWhere(
          (text) => text?.contains('Pluris Haven local report') ?? false,
        );
    expect(report, isNot(contains('Night Garden')));
    expect(report, isNot(contains('current front:')));
  });

  testWidgets('duplicate privacy bucket actions include stable IDs', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository._privacyBuckets = const [
      PrivacyBucketSummary(id: 'bucket-one12345', name: 'Trusted'),
      PrivacyBucketSummary(id: 'bucket-two67890', name: 'Trusted'),
    ];
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Privacy buckets');

    expect(
      find.byTooltip('Edit privacy bucket Trusted (one12345)'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('Edit privacy bucket Trusted (two67890)'),
      findsOneWidget,
    );
    expect(find.byTooltip('Delete Trusted (one12345)'), findsOneWidget);
    expect(find.byTooltip('Delete Trusted (two67890)'), findsOneWidget);
  });

  testWidgets('privacy bucket picker distinguishes duplicate member names', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Privacy buckets');
    await tester.tap(find.byKey(const ValueKey('add-privacy-bucket-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kai ('), findsNWidgets(2));
    await tester.tap(
      find.byKey(const ValueKey('privacy-bucket-member-fake-member-2')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('privacy-bucket-name-field')),
      'Trusted',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-privacy-bucket-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-privacy-bucket-button')));
    await tester.pumpAndSettle();
    expect(repository._privacyBuckets.single.memberIds, ['fake-member-2']);
  });

  testWidgets('sync page points to local encrypted archives', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Sync');

    expect(
      find.textContaining(
        'Use Import / Export to save an encrypted .phx.json archive.',
      ),
      findsOneWidget,
    );
    expect(find.text('Encrypted online backup'), findsNothing);
  });

  testWidgets('empty system name explains why saving is blocked', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Account Settings');
    await tester.tap(find.byTooltip('Edit system profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('system-name-field')), '');
    await tester.tap(find.byKey(const ValueKey('save-system-profile-button')));
    await tester.pumpAndSettle();

    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.byKey(const ValueKey('system-name-field')), findsOneWidget);
    expect(repository._snapshot.systemName, 'Local system');
  });

  testWidgets('adds a local group from the groups section', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Groups');

    expect(find.text('No groups yet'), findsOneWidget);
    expect(find.text('Add a group to organize members.'), findsOneWidget);

    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('group-name-field')),
      'Caretakers',
    );
    await tester.enterText(
      find.byKey(const ValueKey('group-emoji-field')),
      '*',
    );
    await tester.enterText(
      find.byKey(const ValueKey('group-color-hex-field')),
      '00ffaa',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-group-button')));
    await tester.tap(find.byKey(const ValueKey('save-group-button')));
    await tester.pumpAndSettle();

    expect(find.text('Caretakers'), findsOneWidget);
    expect(repository._groups.single.colorHex, '#00FFAA');
    expect(repository._snapshot.groupCount, 1);
  });

  testWidgets('keeps an unnamed group draft open for correction', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Groups');
    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('group-name-field')),
      '   ',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-group-button')));
    await tester.tap(find.byKey(const ValueKey('save-group-button')));
    await tester.pumpAndSettle();

    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.byKey(const ValueKey('group-name-field')), findsOneWidget);
    expect(repository._groups, isEmpty);
  });

  testWidgets('group member picker shows IDs only for duplicate names', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Sage'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Groups');
    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();
    final river = tester.widget<CheckboxListTile>(
      find.byKey(const ValueKey('group-member-fake-member-1')),
    );
    expect(river.subtitle, isNull);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();
    final duplicateRiver = tester.widget<CheckboxListTile>(
      find.byKey(const ValueKey('group-member-fake-member-1')),
    );
    expect(duplicateRiver.subtitle, isNotNull);
  });

  testWidgets('Escape offers to keep an unsaved group', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Groups');
    await tester.tap(find.text('Add group'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('group-name-field')),
      'Caretakers',
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('group-name-field')), findsOneWidget);
    await tester.drag(find.byType(BottomSheet), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('group-name-field')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(repository._groups.single.name, 'Caretakers');
  });

  testWidgets('edits and deletes nested groups locally', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveGroup(
      const GroupDraft(name: 'Gate crew', parentGroupId: 'fake-group-1'),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Groups');
    expect(find.text('Caretakers'), findsOneWidget);
    expect(find.text('Gate crew'), findsOneWidget);

    await tester.tap(find.text('Gate crew'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('group-name-field')),
      'Gatekeepers',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-group-button')));
    await tester.tap(find.byKey(const ValueKey('save-group-button')));
    await tester.pumpAndSettle();

    expect(find.text('Gatekeepers'), findsOneWidget);
    expect(repository._groups.last.name, 'Gatekeepers');
    expect(repository._groups.last.parentGroupId, 'fake-group-1');

    await tester.tap(find.byTooltip('Group actions for Caretakers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Caretakers'), findsNothing);
    expect(find.text('Gatekeepers'), findsOneWidget);
    expect(repository._groups.single.parentGroupId, isNull);
    expect(repository._snapshot.groupCount, 1);
  });

  testWidgets('routes section import actions to import setup', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Import'));
    await tester.pumpAndSettle();

    expect(find.text('Import a file'), findsOneWidget);
    expect(find.text('Choose file'), findsOneWidget);
    expect(find.text('Attach avatars'), findsOneWidget);
    expect(find.text('Service'), findsOneWidget);
  });

  testWidgets('reports unreadable and oversized import files accurately', (
    tester,
  ) async {
    const channel = MethodChannel('works.endoftime.plurishaven/file_dialog');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var pickedName = 'unreadable.json';
    var reportedSize = 10;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickFiles');
      return [
        {
          'name': pickedName,
          'path': '/tmp/pluris-haven-missing-import-file.json',
          'size': reportedSize,
        },
      ];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('choose-import-file-button')));
    await _pumpUntilFound(
      tester,
      find.text('Could not read unreadable.json as an import file.'),
    );
    expect(find.textContaining('empty'), findsNothing);

    pickedName = 'oversized.json';
    reportedSize = 32 * 1024 * 1024 + 1;
    await tester.tap(find.byKey(const ValueKey('choose-import-file-button')));
    await _pumpUntilFound(
      tester,
      find.textContaining('larger than the 32 MiB safety limit'),
    );
  });

  testWidgets('adds a local custom field from custom fields section', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Custom Fields');
    await tester.pumpAndSettle();

    expect(find.text('No custom fields yet'), findsOneWidget);

    await tester.tap(find.text('Add field'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('custom-field-name-field')),
      'Favorite drink',
    );
    await tester.tap(find.byKey(const ValueKey('custom-field-type-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Advanced configuration (JSON)'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-configuration-field')),
      '{"icon":"local_cafe","display":"chips"}',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-privacy-field')),
      'private',
    );
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-custom-field-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-custom-field-button')));
    await tester.pumpAndSettle();

    expect(find.text('Favorite drink'), findsOneWidget);
    expect(find.text('Select - 0 values - private'), findsOneWidget);
    expect(repository._customFields.single.configuration, {
      'icon': 'local_cafe',
      'display': 'chips',
      'choices': <String>[],
    });

    await tester.tap(
      find.byTooltip(RegExp(r'^Custom field actions for Favorite drink \(')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('custom-field-name-field')),
      'Comfort drink',
    );
    await tester.tap(find.byKey(const ValueKey('save-custom-field-button')));
    await tester.pumpAndSettle();

    expect(find.text('Comfort drink'), findsOneWidget);
    expect(find.text('Favorite drink'), findsNothing);

    await tester.tap(find.text('Comfort drink'));
    await tester.pumpAndSettle();
    expect(find.text('System'), findsOneWidget);
    expect(find.text('not set'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-value-field')),
      'shared profile data',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Select - 1 value - private'), findsOneWidget);

    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    final field = repository._customFields.single;
    repository._customFields = [
      CustomFieldSummary(
        id: field.id,
        name: field.name,
        fieldType: field.fieldType,
        privacy: field.privacy,
        position: field.position,
        valueCount: 2,
      ),
    ];
    repository._customFieldValues = [
      ...repository._customFieldValues,
      CustomFieldValueSummary(
        id: 'fake-custom-field-value-1',
        fieldId: field.id,
        memberId: repository._members.single.id,
        value: 'coffee',
      ),
    ];
    repository._customFieldsController.add(repository._customFields);
    repository._customFieldValuesController.add(repository._customFieldValues);
    await tester.pumpAndSettle();

    expect(find.text('Select - 2 values - private'), findsOneWidget);

    await tester.tap(find.text('Comfort drink'));
    await tester.pumpAndSettle();

    expect(find.text('System'), findsOneWidget);
    expect(find.text('shared profile data'), findsOneWidget);
    expect(find.text('Iris'), findsOneWidget);
    expect(find.text('coffee'), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip(RegExp(r'^Custom field actions for Comfort drink \(')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No custom fields yet'), findsOneWidget);
    expect(repository._customFieldValues, isEmpty);
  });

  testWidgets('configures and stores multiselect custom field values', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom Fields');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add field'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-name-field')),
      'Comfort drinks',
    );
    await tester.tap(find.byKey(const ValueKey('custom-field-type-field')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Multiple select').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-choices-field')),
      'Coffee\nTea\ncoffee',
    );
    await tester.tap(find.byKey(const ValueKey('save-custom-field-button')));
    await tester.pumpAndSettle();

    final field = repository._customFields.single;
    expect(field.fieldType, 'multiselect');
    expect(field.configuration['choices'], ['Coffee', 'Tea']);

    await tester.tap(find.text('Comfort drinks'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Coffee'));
    await tester.tap(find.widgetWithText(FilterChip, 'Tea'));
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();

    expect(repository._customFieldValues.single.value, ['Coffee', 'Tea']);
  });

  testWidgets('stores boolean and structured JSON custom field values', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    repository._customFields = const [
      CustomFieldSummary(
        id: 'boolean-field',
        name: 'Needs support',
        fieldType: 'boolean',
        position: 0,
        valueCount: 0,
      ),
      CustomFieldSummary(
        id: 'json-field',
        name: 'Structured profile',
        fieldType: 'json',
        position: 1,
        valueCount: 0,
      ),
    ];
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom Fields');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Needs support'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('custom-field-value-field')));
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();
    expect(
      repository._customFieldValues
          .singleWhere((value) => value.fieldId == 'boolean-field')
          .value,
      isTrue,
    );

    await tester.tap(find.text('Structured profile'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-value-field')),
      '{bad json',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter valid JSON.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('custom-field-value-field')),
      '{"energy": 7, "safe": true}',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();
    expect(
      repository._customFieldValues
          .singleWhere((value) => value.fieldId == 'json-field')
          .value,
      const {'energy': 7, 'safe': true},
    );
  });

  testWidgets('date field accepts typed dates and rejects invalid dates', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    repository._customFields = const [
      CustomFieldSummary(
        id: 'date-field',
        name: 'Anniversary',
        fieldType: 'date',
        position: 0,
        valueCount: 0,
      ),
    ];
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom Fields');
    await tester.tap(find.text('Anniversary'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('custom-field-value-field'));
    expect(tester.widget<TextField>(field).readOnly, isFalse);
    expect(find.byTooltip('Choose date'), findsOneWidget);
    await tester.enterText(field, '2026-02-31');
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid date as YYYY-MM-DD.'), findsOneWidget);
    expect(repository._customFieldValues, isEmpty);

    await tester.enterText(field, '2026-02-28');
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();
    expect(repository._customFieldValues.single.value, '2026-02-28');
  });

  testWidgets('link and colour fields reject values they cannot render', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    repository._customFields = const [
      CustomFieldSummary(
        id: 'link-field',
        name: 'Reference link',
        fieldType: 'url',
        position: 0,
        valueCount: 0,
      ),
      CustomFieldSummary(
        id: 'colour-field',
        name: 'Accent',
        fieldType: 'color',
        position: 1,
        valueCount: 0,
      ),
    ];
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom Fields');
    await tester.tap(find.text('Reference link'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('custom-field-value-field'));
    final save = find.byKey(const ValueKey('save-custom-field-value-button'));
    await tester.enterText(field, 'not a url');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a link starting with https:// or http://.'),
      findsOneWidget,
    );
    expect(repository._customFieldValues, isEmpty);
    await tester.enterText(field, 'https://example.org/help');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      repository._customFieldValues.single.value,
      'https://example.org/help',
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accent'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('custom-field-system-value-row')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(field, 'blue');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Use 6 hex digits, like #F2C75C.'), findsOneWidget);
    expect(repository._customFieldValues, hasLength(1));
  });

  testWidgets('renders Markdown fields without loading embedded images', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    repository._customFields = const [
      CustomFieldSummary(
        id: 'markdown-field',
        name: 'Profile notes',
        fieldType: 'markdown',
        position: 0,
        valueCount: 1,
      ),
    ];
    repository._customFieldValues = const [
      CustomFieldValueSummary(
        id: 'markdown-value',
        fieldId: 'markdown-field',
        value:
            '**Important** [reference](https://example.com) '
            '![tracker](https://example.com/tracker.png)',
      ),
    ];
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Custom Fields');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile notes'));
    await tester.pumpAndSettle();

    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.byIcon(Icons.hide_image_outlined), findsOneWidget);
  });

  testWidgets('shows custom field values on member profiles', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    repository._customFields = const [
      CustomFieldSummary(
        id: 'fake-custom-field-1',
        name: 'Favorite drink',
        fieldType: 'text',
        privacy: 'private',
        position: 0,
        valueCount: 1,
      ),
    ];
    repository._customFieldValues = [
      CustomFieldValueSummary(
        id: 'fake-custom-field-value-1',
        fieldId: 'fake-custom-field-1',
        memberId: repository._members.single.id,
        value: 'coffee',
      ),
    ];

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Members');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Iris'));
    await tester.pumpAndSettle();

    expect(find.text('Data'), findsOneWidget);
    expect(find.text('Favorite drink'), findsOneWidget);
    expect(find.text('coffee'), findsOneWidget);
    expect(find.text('private'), findsOneWidget);

    await tester.ensureVisible(find.text('Favorite drink'));
    await tester.tap(find.text('Favorite drink'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-field-value-field')),
      'tea',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-custom-field-value-button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('tea'), findsOneWidget);
    expect(find.text('coffee'), findsNothing);

    await tester.ensureVisible(find.text('Favorite drink'));
    await tester.tap(find.text('Favorite drink'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('not set'), findsWidgets);
    expect(find.text('tea'), findsNothing);
    expect(repository._customFieldValues, isEmpty);
  });

  testWidgets('adds a local note from the notes section', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(
      const MemberDraft(displayName: 'River', colorHex: '#AA66CC'),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Notes');

    expect(find.text('No notes yet'), findsOneWidget);

    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('note-title-field')),
      'Grounding',
    );
    await tester.tap(find.byKey(const ValueKey('note-member-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('River').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-body-field')),
      'Drink water and check meds.',
    );
    await tester.tap(find.byKey(const ValueKey('save-note-button')));
    await tester.pumpAndSettle();

    expect(find.text('Grounding'), findsOneWidget);
    expect(find.textContaining('River note'), findsOneWidget);
    expect(find.textContaining('Drink water and check meds.'), findsOneWidget);
    expect(repository._notes.single.memberId, 'fake-member-1');
    expect(repository._snapshot.noteCount, 1);

    await tester.enterText(find.byType(TextField).first, 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No matching notes'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'water');
    await tester.pumpAndSettle();
    expect(find.text('Grounding'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'river');
    await tester.pumpAndSettle();
    expect(find.text('Grounding'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Grounding'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-title-field')),
      'Grounding edited',
    );
    await tester.enterText(
      find.byKey(const ValueKey('note-body-field')),
      'Drink water and check meds before bed.',
    );
    await tester.tap(find.byKey(const ValueKey('save-note-button')));
    await tester.pumpAndSettle();

    expect(find.text('Grounding edited'), findsOneWidget);
    expect(
      repository._notes.single.body,
      'Drink water and check meds before bed.',
    );
    expect(repository._notes.single.memberId, 'fake-member-1');

    await tester.tap(find.byTooltip('Delete note Grounding edited'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Grounding'), findsNothing);
    expect(find.text('No notes yet'), findsOneWidget);
    expect(repository._snapshot.noteCount, 0);
  });

  testWidgets('blank notes stay open and title-only notes save', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Notes');
    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-note-button')));
    await tester.pumpAndSettle();
    expect(find.text('Write something before saving.'), findsOneWidget);
    expect(find.byKey(const ValueKey('note-title-field')), findsOneWidget);
    expect(repository._notes, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('note-title-field')),
      'A title is enough',
    );
    await tester.tap(find.byKey(const ValueKey('save-note-button')));
    await tester.pumpAndSettle();
    expect(repository._notes.single.title, 'A title is enough');
    expect(repository._notes.single.body, isEmpty);
  });

  testWidgets('note actions show IDs only for duplicate titles', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveNote(const NoteDraft(title: 'Plan', body: 'One'));
    await repository.saveNote(const NoteDraft(title: 'Plan', body: 'Two'));
    await repository.saveNote(
      const NoteDraft(title: 'Reminder', body: 'Three'),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Notes');

    expect(find.byTooltip('Delete note Reminder'), findsOneWidget);
    expect(
      find.byTooltip(RegExp(r'^Delete note Plan \([^)]+\)$')),
      findsNWidgets(2),
    );
  });

  testWidgets('notes list shows readable Markdown excerpts', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveNote(
      const NoteDraft(
        title: 'Reminder',
        body:
            '**Bring water** and [check the map](https://example.com).\n- Rest',
      ),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Notes');

    expect(
      find.textContaining('Bring water and check the map.'),
      findsOneWidget,
    );
    expect(find.textContaining('**Bring water**'), findsNothing);
    expect(repository._notes.single.body, contains('**Bring water**'));
  });

  testWidgets('journal title-only entry keeps its about-member target', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Journals');
    await tester.tap(find.byKey(const ValueKey('add-journal-entry-button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();
    expect(find.text('Write something before saving.'), findsOneWidget);
    expect(find.byKey(const ValueKey('journal-title-field')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('journal-title-field')),
      'About today',
    );
    await tester.tap(find.byKey(const ValueKey('journal-member-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('River').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('journal-author-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kai').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    final saveStartedAt = DateTime.now().toUtc();
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();
    expect(repository._journals.single.title, 'About today');
    expect(
      repository._journals.single.createdAt.isBefore(saveStartedAt),
      isFalse,
    );
    expect(repository._journals.single.body, isEmpty);
    expect(repository._journals.single.memberId, 'fake-member-1');
    expect(repository._journals.single.authorMemberId, 'fake-member-2');
    expect(find.text('Written by Kai'), findsOneWidget);

    await tester.tap(find.text('About a member'));
    await tester.pumpAndSettle();
    expect(find.text('About today'), findsOneWidget);
    await tester.tap(find.text('System journal'));
    await tester.pumpAndSettle();
    expect(find.text('About today'), findsNothing);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('About today'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-member-field')), findsNothing);
    expect(find.text('Written by: Kai'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('edit-journal-entry-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('journal-member-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System journal').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();
    expect(repository._journals.single.memberId, isNull);
    expect(repository._journals.single.authorMemberId, 'fake-member-2');
  });

  testWidgets('editing a journal date keeps its recorded time', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    final recordedAt = DateTime(2025, 1, 15, 12, 30).toUtc();
    repository._journals = [
      JournalEntry(
        id: 'backdated-journal',
        systemId: localSystemId,
        title: 'Backdated note',
        body: 'A past entry.',
        visibility: 'system',
        createdAt: recordedAt,
        updatedAt: recordedAt,
      ),
    ];
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Journals');
    await tester.tap(find.text('Backdated note'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-date-field')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('edit-journal-entry-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('journal-date-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('16').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();

    final savedDate = repository._journals.single.createdAt.toLocal();
    expect(savedDate, DateTime(2025, 1, 16, 12, 30));
  });

  testWidgets('creates edits searches and deletes journal entries', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Journals');
    expect(find.text('No journal entries yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('add-journal-entry-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('journal-title-field')),
      'Long day',
    );
    await tester.enterText(
      find.byKey(const ValueKey('journal-body-field')),
      '**Lots happened** after switching.',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();

    expect(find.text('Long day'), findsOneWidget);
    expect(
      repository._journals.single.body,
      '**Lots happened** after switching.',
    );
    expect(find.text('Lots happened after switching.'), findsWidgets);
    expect(find.textContaining('**Lots happened**'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'switching');
    await tester.pumpAndSettle();
    expect(find.text('Long day'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No matching journals'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Long day'));
    await tester.pumpAndSettle();
    expect(find.text('Lots happened after switching.'), findsWidgets);
    expect(find.byKey(const ValueKey('journal-title-field')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('edit-journal-entry-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('journal-title-field')),
      'Long day edited',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-journal-entry-button')),
    );
    await tester.tap(find.byKey(const ValueKey('save-journal-entry-button')));
    await tester.pumpAndSettle();

    expect(find.text('Long day edited'), findsOneWidget);

    await tester.ensureVisible(
      find.byTooltip('Delete journal entry Long day edited'),
    );
    await tester.tap(find.byTooltip('Delete journal entry Long day edited'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository._journals, isEmpty);
    expect(find.text('No journal entries yet'), findsOneWidget);
  });

  testWidgets('Escape offers to keep a dirty journal draft', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Journals');
    await tester.tap(find.byKey(const ValueKey('add-journal-entry-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('journal-body-field')),
      'Unfinished words',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    expect(find.text('Unfinished words'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Unfinished words'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(BottomSheet), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('Unfinished words'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(repository._journals.single.body, 'Unfinished words');
  });

  testWidgets('dirty note dismissal can discard explicitly', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Notes');
    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('note-body-field')),
      'Unsaved note',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Discard changes'));
    await tester.pumpAndSettle();
    expect(repository._notes, isEmpty);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add note'))
          .focusNode
          ?.hasFocus,
      isTrue,
    );
  });

  testWidgets('adds a local message from the chat section', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(
      const MemberDraft(displayName: 'Sage', colorHex: '#66CCAA'),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Chat');
    await tester.pumpAndSettle();

    expect(find.text('No messages yet'), findsOneWidget);

    await tester.tap(find.text('Add message'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('message-member-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sage').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-board-kind-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Member board').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-board-member-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sage').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('message-body-field')),
      'Check in after dinner.',
    );
    await tester.tap(find.byKey(const ValueKey('save-message-button')));
    await tester.pumpAndSettle();

    expect(find.text('Check in after dinner.'), findsOneWidget);
    expect(find.textContaining('Sage -'), findsOneWidget);
    expect(repository._messages.single.memberId, 'fake-member-1');
    expect(repository._messages.single.boardKind, 'member');
    expect(repository._messages.single.boardMemberId, 'fake-member-1');

    await tester.enterText(find.byType(TextField).first, 'sage');
    await tester.pumpAndSettle();
    expect(find.text('Check in after dinner.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Check in after dinner.'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('message-revision-history-button')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('message-body-field')),
      'Check in after dinner. Bring water.',
    );
    await tester.tap(find.byKey(const ValueKey('save-message-button')));
    await tester.pumpAndSettle();

    expect(find.text('Check in after dinner. Bring water.'), findsOneWidget);
    expect(repository._messages.single.memberId, 'fake-member-1');

    await tester.tap(
      find.byTooltip(RegExp(r'^Message actions for Sage \(.+\)$')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository._messages, isEmpty);
    expect(find.text('No messages yet'), findsOneWidget);
  });

  testWidgets('removed messages can be restored or erased', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMessage(const MessageDraft(body: 'Keep this nearby'));
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Chat');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(RegExp(r'^Message actions for')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('restore or erase'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Keep this nearby'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('removed-messages-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Keep this nearby'), findsOneWidget);
    await tester.tap(find.byTooltip(RegExp(r'^Message actions for')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Keep this nearby'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('removed-messages-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Keep this nearby'), findsOneWidget);
    final message = (await database.select(database.messages).get()).single;
    await repository.deleteMessage(message.id);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('removed-messages-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(RegExp(r'^Message actions for')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase content'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ID-only marker'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Erase content'));
    await tester.pumpAndSettle();

    expect(find.text('Keep this nearby'), findsNothing);
    final erased = (await database.select(database.messages).get()).single;
    expect(erased.purgedAt, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('chat draft can be saved after backing out', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Chat');
    await tester.tap(find.text('Add message'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('message-body-field')),
      'A message worth keeping',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('A message worth keeping'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
    await tester.pumpAndSettle();
    expect(repository._messages.single.body, 'A message worth keeping');
  });

  testWidgets(
    'chat sender follows one fronter and stays explicit for co-fronting',
    (tester) async {
      final repository = FakeHavenRepository(_testHomeSnapshot);
      addTearDown(repository.close);
      await repository.saveMember(const MemberDraft(displayName: 'Wren'));
      await repository.saveMember(const MemberDraft(displayName: 'Sol'));
      await repository.setFrontMembers(['fake-member-1']);

      await tester.pumpWidget(PlurisHavenApp(repository: repository));
      await tester.pump();
      await openDrawerSection(tester, 'Chat');
      await tester.tap(find.text('Add message'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('message-member-field')),
          matching: find.text('Wren'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('message-body-field')),
        'I can help.',
      );
      await tester.tap(find.byKey(const ValueKey('save-message-button')));
      await tester.pumpAndSettle();
      expect(repository._messages.single.memberId, 'fake-member-1');

      await repository.setFrontMembers(['fake-member-1', 'fake-member-2']);
      await tester.tap(find.text('Add message'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('message-member-field')),
          matching: find.text('System message'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('sends a local message to a configured channel', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveChatCategory(
      const ChatCategoryDraft(name: 'Daily life'),
    );
    await repository.saveChatChannel(
      const ChatChannelDraft(
        name: 'kitchen',
        categoryId: 'fake-chat-category-1',
      ),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Chat');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add message'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-board-kind-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Channel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('message-channel-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('kitchen').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('message-body-field')),
      'Tea is ready.',
    );
    await tester.tap(find.byKey(const ValueKey('save-message-button')));
    await tester.pumpAndSettle();

    expect(repository._messages.single.boardKind, 'channel');
    expect(repository._messages.single.channelId, 'fake-chat-channel-1');
    expect(find.textContaining('kitchen channel'), findsOneWidget);

    await repository.saveChatChannel(const ChatChannelDraft(name: 'garden'));
    await repository.saveMessage(
      const MessageDraft(
        body: 'The plants are watered.',
        boardKind: 'channel',
        channelId: 'fake-chat-channel-2',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Channel').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-category-filter-null')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily life').last);
    await tester.pumpAndSettle();
    expect(find.text('Tea is ready.'), findsOneWidget);
    expect(find.text('The plants are watered.'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('chat-category-filter-fake-chat-category-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All categories').last);
    await tester.pumpAndSettle();
    expect(find.text('The plants are watered.'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('chat-channel-filter-null')),
    );
    await tester.tap(find.byKey(const ValueKey('chat-channel-filter-null')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily life / kitchen').last);
    await tester.pumpAndSettle();
    expect(find.text('Tea is ready.'), findsOneWidget);
    expect(find.text('The plants are watered.'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('chat-channel-filter-fake-chat-channel-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('garden').last);
    await tester.pumpAndSettle();
    expect(find.text('Tea is ready.'), findsNothing);
    expect(find.text('The plants are watered.'), findsOneWidget);
  });

  testWidgets('manages local chat categories and channels', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Chat');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Manage channels'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-chat-category-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('chat-category-name-field')),
      'Daily life',
    );
    await tester.tap(find.byKey(const ValueKey('save-chat-category-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-chat-channel-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('chat-channel-name-field')),
      'kitchen',
    );
    await tester.tap(find.byKey(const ValueKey('chat-channel-category-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily life').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-chat-channel-button')));
    await tester.pumpAndSettle();

    expect(repository._chatCategories.single.name, 'Daily life');
    expect(repository._chatChannels.single.name, 'kitchen');
    expect(
      find.byTooltip(RegExp(r'^Delete channel kitchen \(.+\)$')),
      findsOneWidget,
    );
    expect(
      find.byTooltip(RegExp(r'^Delete category Daily life \(.+\)$')),
      findsOneWidget,
    );
    expect(
      repository._chatChannels.single.categoryId,
      repository._chatCategories.single.id,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Manage channels'),
          )
          .focusNode
          ?.hasFocus,
      isTrue,
    );
  });

  testWidgets('adds a local reminder from the reminders section', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Reminders');
    await tester.pumpAndSettle();

    expect(find.text('No reminders yet'), findsOneWidget);

    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('reminder-title-field')),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.tap(
      find.byKey(const ValueKey('reminder-schedule-kind-field')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reminder-weekday-5')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-time-field')),
      '08:30',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reminder-body-field')),
      'With water',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();

    expect(find.text('Medication'), findsOneWidget);
    expect(find.textContaining('Weekly on Monday, Friday at'), findsOneWidget);
    expect(find.textContaining('8:30'), findsOneWidget);
    expect(find.text('With water'), findsOneWidget);
    expect(find.text('on'), findsOneWidget);
    expect(repository._reminders.single.scheduleKind, 'weekly');
    expect(repository._reminders.single.scheduleTime, '08:30');
    expect(repository._reminders.single.scheduleDowMask, (1 << 0) | (1 << 4));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(repository._reminders.single.enabled, isFalse);
    expect(find.text('off'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(repository._reminders.single.enabled, isTrue);
    expect(find.text('on'), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Delete reminder ')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Medication'), findsNothing);
    expect(find.text('No reminders yet'), findsOneWidget);
  });

  testWidgets('reminder save failure keeps the draft open', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository.failReminderSave = true;
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not save this reminder. Check whether it still exists and try again.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('reminder-title-field')), findsOneWidget);
    expect(repository._reminders, isEmpty);
  });

  testWidgets('Escape offers to save an unfinished reminder', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reminder-title-field')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
    await tester.pumpAndSettle();
    expect(repository._reminders.single.title, 'Medication');
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Add reminder'),
          )
          .focusNode
          ?.hasFocus,
      isTrue,
    );
  });

  testWidgets('rapid reminder save taps create one reminder', (tester) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    final saveGate = Completer<void>();
    repository.reminderSaveGate = saveGate;
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    final save = find.byKey(const ValueKey('save-reminder-button'));
    await tester.tap(save);
    await tester.tap(save);
    expect(repository._reminders, isEmpty);
    saveGate.complete();
    await tester.pumpAndSettle();
    expect(repository._reminders, hasLength(1));
  });

  testWidgets('notification failure does not lose a saved reminder', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    showAddReminderSheet(
      tester.element(find.byType(RemindersPage)),
      repository,
      notificationService: NotificationService.forTesting(
        permissionChecker: () async => true,
        permissionRequester: () async => true,
        scheduledReminderDelivery: () async =>
            throw StateError('OS unavailable'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();

    expect(repository._reminders, hasLength(1));
    expect(find.byKey(const ValueKey('reminder-title-field')), findsNothing);
    expect(
      find.text(
        'Reminder saved, but its notification could not be set. Check notification settings.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('unscheduled reminder reports notification failure', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    showAddReminderSheet(
      tester.element(find.byType(RemindersPage)),
      repository,
      notificationService: NotificationService.forTesting(
        permissionChecker: () async => true,
        permissionRequester: () async => true,
        scheduledReminderDelivery: () async => false,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();

    expect(repository._reminders, hasLength(1));
    expect(
      find.text(
        'Reminder saved, but its notification could not be set. Check notification settings.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('saves 9am and 9.30pm as durable reminder times', (tester) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Meds',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reminder-time-field')),
      '9am',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();
    expect(repository._reminders.single.scheduleTime, '09:00');

    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Evening meds',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reminder-time-field')),
      '9.30pm',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();
    expect(
      repository._reminders
          .singleWhere((reminder) => reminder.title == 'Evening meds')
          .scheduleTime,
      '21:30',
    );
  });

  testWidgets('corrects a saved reminder without silently clearing its time', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    final id = await repository.saveReminder(
      const ReminderDraft(
        title: 'Meds',
        scheduleText: 'Weekly on Friday',
        scheduleKind: 'weekly',
        scheduleDowMask: 1 << 4,
      ),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.tap(find.byTooltip(RegExp(r'^Edit reminder ')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-time-field')),
      '25:99',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid time, such as 09:00 or 9am.'),
      findsOneWidget,
    );
    expect(repository._reminders.single.scheduleTime, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('reminder-time-field')),
      '10:15',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();
    expect(repository._reminders.single.id, id);
    expect(repository._reminders.single.scheduleTime, '10:15');
    expect(repository._reminders.single.scheduleDowMask, 1 << 4);
  });

  testWidgets('stores an after-front reminder with a stable member target', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'Iris'));

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Reminders');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Check in',
    );
    await tester.tap(
      find.byKey(const ValueKey('reminder-schedule-kind-field')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('After a front starts').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('reminder-after-front-delay-field')),
          )
          .decoration
          ?.helperMaxLines,
      3,
    );
    await tester.tap(find.byKey(const ValueKey('reminder-front-detail-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iris').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder-after-front-delay-field')),
      '1h 30m',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pumpAndSettle();

    final reminder = repository._reminders.single;
    expect(reminder.scheduleKind, 'after_front');
    expect(reminder.triggerType, 'event');
    expect(reminder.triggerMemberId, 'fake-member-1');
    expect(reminder.triggerEvent, 'front_started');
    expect(reminder.delaySeconds, 5400);
    expect(find.text('1 hour 30 minutes after Iris fronts'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined).last);
    await tester.pumpAndSettle();
    final delayField = tester.widget<TextField>(
      find.byKey(const ValueKey('reminder-after-front-delay-field')),
    );
    expect(delayField.controller?.text, '1h 30m');
  });

  testWidgets(
    'reminder setup checks granted notification permission without requesting again',
    (tester) async {
      final repository = FakeHavenRepository(_testHomeSnapshot);
      addTearDown(repository.close);
      var permissionChecks = 0;
      var permissionRequests = 0;
      final notifications = NotificationService.forTesting(
        permissionChecker: () async {
          permissionChecks++;
          return true;
        },
        permissionRequester: () async {
          permissionRequests++;
          return true;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AddReminderSheet(
              repository: repository,
              notificationService: notifications,
            ),
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('reminder-title-field')),
        'Medication',
      );
      await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
      await tester.pumpAndSettle();

      expect(repository._reminders, hasLength(1));
      expect(permissionChecks, greaterThanOrEqualTo(1));
      expect(permissionRequests, 0);
    },
  );

  testWidgets('reminder remains saved when notification permission is denied', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    var permissionChecks = 0;
    var permissionRequests = 0;
    final notifications = NotificationService.forTesting(
      permissionChecker: () async {
        permissionChecks++;
        return false;
      },
      permissionRequester: () async {
        permissionRequests++;
        return false;
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AddReminderSheet(
            repository: repository,
            notificationService: notifications,
          ),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('reminder-title-field')),
      'Medication',
    );
    await tester.tap(find.byKey(const ValueKey('save-reminder-button')));
    await tester.pump();
    await tester.pump();

    expect(repository._reminders, hasLength(1));
    expect(permissionChecks, greaterThanOrEqualTo(1));
    expect(permissionRequests, 1);
    expect(
      find.text(
        'Notification permission was not granted. Your reminders stay saved.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('after-front reminders never request notification permission', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveReminder(
      const ReminderDraft(
        title: 'Check in',
        scheduleText: 'After a front starts',
        scheduleKind: 'after_front',
        triggerType: 'event',
        triggerEvent: 'front_started',
      ),
    );
    var permissionChecks = 0;
    var permissionRequests = 0;
    final notifications = NotificationService.forTesting(
      permissionChecker: () async {
        permissionChecks++;
        return false;
      },
      permissionRequester: () async {
        permissionRequests++;
        return true;
      },
    );
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await deliverAfterFrontReminders(
      context,
      repository,
      repository._reminders,
      notificationService: notifications,
    );

    expect(permissionChecks, 1);
    expect(permissionRequests, 0);
    expect(repository._notificationEvents, isEmpty);
  });

  testWidgets('after-front reminders record an event only after delivery', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await repository.saveReminder(
      const ReminderDraft(
        title: 'Check in',
        scheduleText: 'After a front starts',
        scheduleKind: 'after_front',
        triggerType: 'event',
        triggerEvent: 'front_started',
      ),
    );
    var permissionRequests = 0;
    var deliveries = 0;
    final notifications = NotificationService.forTesting(
      permissionChecker: () async => true,
      permissionRequester: () async {
        permissionRequests++;
        return true;
      },
      triggeredReminderDelivery: () async {
        deliveries++;
        return true;
      },
    );
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await deliverAfterFrontReminders(
      context,
      repository,
      repository._reminders,
      notificationService: notifications,
    );

    expect(permissionRequests, 0);
    expect(deliveries, 1);
    expect(repository._notificationEvents, hasLength(1));
  });

  testWidgets('desktop options do not claim mobile privacy controls', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AppOptionsPage(
            snapshot: _testHomeSnapshot,
            customization: AppCustomization.defaults,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Block screenshots'), findsNothing);
    expect(find.text('Fronting notification'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'front status notification only requests permission when needed',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = FakeHavenRepository(_testHomeSnapshot);
      addTearDown(repository.close);
      var permissionChecks = 0;
      var permissionRequests = 0;
      final notifications = NotificationService.forTesting(
        permissionChecker: () async {
          permissionChecks++;
          return true;
        },
        permissionRequester: () async {
          permissionRequests++;
          return true;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AppOptionsPage(
              snapshot: _testHomeSnapshot,
              customization: AppCustomization.defaults,
              repository: repository,
              notificationService: notifications,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Fronting notification'));
      await tester.pumpAndSettle();

      expect(permissionChecks, 1);
      expect(permissionRequests, 0);
      expect(repository._customization.frontStatusNotification, isTrue);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'front status notification stays disabled when permission is denied',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = FakeHavenRepository(_testHomeSnapshot);
      addTearDown(repository.close);
      var permissionRequests = 0;
      final notifications = NotificationService.forTesting(
        permissionChecker: () async => false,
        permissionRequester: () async {
          permissionRequests++;
          return false;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AppOptionsPage(
              snapshot: _testHomeSnapshot,
              customization: AppCustomization.defaults,
              repository: repository,
              notificationService: notifications,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Fronting notification'));
      await tester.pumpAndSettle();

      expect(permissionRequests, 1);
      expect(repository._customization.frontStatusNotification, isFalse);
      expect(
        find.text(
          'Notification permission was not granted. Your reminders stay saved.',
        ),
        findsOneWidget,
      );
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('invalid poll keeps its draft until options are corrected', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Polls');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create poll'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('poll-question-field')),
      'Dinner?',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-0')),
      'Soup',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-1')),
      'soup',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-poll-button')));
    await tester.tap(find.byKey(const ValueKey('save-poll-button')));
    await tester.pumpAndSettle();

    expect(find.text('Add at least two different options.'), findsOneWidget);
    expect(find.byKey(const ValueKey('poll-question-field')), findsOneWidget);
    expect(await database.select(database.polls).get(), isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-1')),
      'Rice',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-poll-button')));
    await tester.tap(find.byKey(const ValueKey('save-poll-button')));
    await tester.pumpAndSettle();
    expect(await database.select(database.polls).get(), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('creates and votes on a local poll', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await openDrawerSection(tester, 'Polls');
    await tester.pumpAndSettle();

    expect(find.text('No polls yet'), findsOneWidget);

    await tester.tap(find.text('Create poll'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('poll-question-field')),
      'Dinner?',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-0')),
      'Soup',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-1')),
      'Rice',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-poll-button')));
    await tester.tap(find.byKey(const ValueKey('save-poll-button')));
    await tester.pumpAndSettle();

    expect(find.text('Dinner?'), findsOneWidget);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Vote history'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Dinner?: Soup'), findsOneWidget);
    expect(find.bySemanticsLabel('Dinner?'), findsOneWidget);
    expect(find.bySemanticsLabel('Soup, not selected'), findsNothing);
    expect(find.bySemanticsLabel('Vote history: Dinner?'), findsOneWidget);
    expect(find.byTooltip('Delete poll: Dinner?'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Dinner?'))
          .getSemanticsData()
          .flagsCollection
          .isHeader,
      isTrue,
    );

    await tester.tap(find.text('Soup'));
    await tester.pumpAndSettle();

    final votedPoll = (await repository.watchPolls().first).single;
    expect(votedPoll.selectedCount, 1);
    expect(votedPoll.options.first.selected, isTrue);
    expect(find.bySemanticsLabel('Dinner?: Soup'), findsOneWidget);
    expect(find.bySemanticsLabel('Soup, selected'), findsNothing);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Dinner?: Soup'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect((await repository.watchPolls().first).single.closed, isTrue);
    expect(find.text('Closed'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete poll: Dinner?'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Dinner?'), findsNothing);
    expect(find.text('No polls yet'), findsOneWidget);
    semantics.dispose();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('duplicate poll questions have distinct accessible actions', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    for (var index = 0; index < 2; index++) {
      await repository.savePoll(
        const PollDraft(
          question: 'Dinner?',
          kind: PollKind.singleChoice,
          options: ['Soup', 'Rice'],
        ),
      );
    }

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Polls');
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    final polls = await repository.watchPolls().first;
    expect(polls, hasLength(2));
    for (var index = 0; index < polls.length; index++) {
      final question = 'Dinner?, poll ${index + 1} of ${polls.length}';
      expect(find.bySemanticsLabel(question), findsOneWidget);
      expect(find.bySemanticsLabel('$question: Soup'), findsOneWidget);
      expect(find.bySemanticsLabel('Vote history: $question'), findsOneWidget);
      expect(find.byTooltip('Delete poll: $question'), findsOneWidget);
    }
    semantics.dispose();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('cofronters vote separately through the poll screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = testRepository(database);
    await repository.ensureLocalSystem();
    await repository.saveMember(const MemberDraft(displayName: 'Kai'));
    await repository.saveMember(const MemberDraft(displayName: 'River'));
    final members = await repository.watchMembers().first;
    await repository.setFrontMembers([for (final member in members) member.id]);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Polls');
    await tester.tap(find.text('Create poll'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('poll-question-field')),
      'Dinner?',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-0')),
      'Soup',
    );
    await tester.enterText(
      find.byKey(const ValueKey('poll-option-field-1')),
      'Rice',
    );
    await tester.tap(find.byKey(const ValueKey('poll-vote-mode-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Votes by member').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('save-poll-button')));
    await tester.tap(find.byKey(const ValueKey('save-poll-button')));
    await tester.pumpAndSettle();

    final poll = (await repository.watchPolls().first).single;
    await tester.tap(find.byKey(ValueKey('poll-voter-${poll.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kai').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soup'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('poll-voter-${poll.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('River').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rice'));
    await tester.pumpAndSettle();

    final voted = (await repository.watchPolls().first).single;
    expect(voted.voteMode, PollVoteMode.perMember);
    expect(voted.options.first.memberIds, {
      members.singleWhere((m) => m.displayName == 'Kai').id,
    });
    expect(voted.options.last.memberIds, {
      members.singleWhere((m) => m.displayName == 'River').id,
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('updates customization from the app options page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('App options'));
    await tester.tap(find.text('App options'));
    await tester.pumpAndSettle();

    expect(find.text('Dark'), findsOneWidget);
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Light'), findsOneWidget);

    await tester.tap(find.text('Visual style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simply Plural style'));
    await tester.pumpAndSettle();
    expect(
      (await repository.loadCustomization()).visualTheme,
      HavenVisualTheme.simplyPlural,
    );

    await tester.tap(find.text('Visual style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ampersand style'));
    await tester.pumpAndSettle();
    expect(
      (await repository.loadCustomization()).visualTheme,
      HavenVisualTheme.ampersand,
    );

    await tester.tap(find.text('Visual style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Material You'));
    await tester.pumpAndSettle();
    expect(
      (await repository.loadCustomization()).visualTheme,
      HavenVisualTheme.materialYou,
    );

    await tester.tap(find.text('Accent color'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('current-accent-hex')), findsOneWidget);
    expect(find.text('#7B61FF'), findsWidgets);
    await tester.enterText(
      find.byKey(const ValueKey('custom-accent-hex-field')),
      '12abef',
    );
    await tester.tap(find.byKey(const ValueKey('save-custom-accent-button')));
    await tester.pumpAndSettle();
    expect((await repository.loadCustomization()).customAccentHex, '#12ABEF');

    await tester.tap(find.text('Accent color'));
    await tester.pumpAndSettle();
    expect(find.text('#12ABEF'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('copy-accent-hex-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clear-custom-accent-button')));
    await tester.pumpAndSettle();
    expect((await repository.loadCustomization()).customAccentHex, isNull);

    await tester.tap(find.text('Compact dashboard'));
    await tester.pumpAndSettle();
    expect((await repository.loadCustomization()).compactDashboard, isTrue);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('language-setting-row')),
      220,
    );
    await tester.tap(find.byKey(const ValueKey('language-setting-row')));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('language-option-ar')).first);
    await tester.pumpAndSettle();
    expect((await repository.loadCustomization()).languageCode, 'ar');

    final pageScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Analytics'),
      220,
      scrollable: pageScrollable,
    );
    final analyticsSwitch = find.descendant(
      of: find.byType(DashboardShortcutManager),
      matching: find.byKey(const ValueKey('shortcut-visible-analytics')),
    );
    await tester.scrollUntilVisible(
      analyticsSwitch,
      220,
      scrollable: pageScrollable,
    );
    final shortcutOrder =
        (await repository.loadCustomization()).dashboardShortcutOrderIds;
    await tester.tap(analyticsSwitch);
    await tester.pumpAndSettle();
    expect(
      (await repository.loadCustomization()).dashboardShortcutOrderIds,
      shortcutOrder,
    );
    expect(
      (await repository.loadCustomization()).dashboardShortcutIds,
      isNot(contains('analytics')),
    );
    await tester.scrollUntilVisible(
      find.text('Restore default dashboard shortcuts'),
      220,
      scrollable: pageScrollable,
      maxScrolls: 30,
    );
    await tester.tap(find.text('Restore default dashboard shortcuts'));
    await tester.pumpAndSettle();
    expect(
      (await repository.loadCustomization()).dashboardShortcutIds,
      defaultDashboardShortcutIds,
    );
  });

  testWidgets('dashboard shortcut stays under the finger when hidden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'App options');

    final toggle = find.byKey(const ValueKey('shortcut-visible-groups'));
    await tester.scrollUntilVisible(
      toggle,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final before = tester.getCenter(toggle);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('shortcut-up-groups')))
          .tooltip,
      'Move up: Groups',
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect((tester.getCenter(toggle).dy - before.dy).abs(), lessThan(30));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect((tester.getCenter(toggle).dy - before.dy).abs(), lessThan(30));
  });

  testWidgets('settings picker returns focus to its launching row', (
    tester,
  ) async {
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'App options');
    await tester.tap(find.text('Visual style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Material You'));
    await tester.pumpAndSettle();

    final row = find.widgetWithText(SpSettingsRow, 'Visual style');
    final inkWell = tester.widget<InkWell>(
      find.descendant(of: row, matching: find.byType(InkWell)),
    );
    expect(inkWell.focusNode?.hasFocus, isTrue);
  });

  testWidgets('keeps an intentionally empty dashboard shortcut list', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await repository.setDashboardShortcutIds(const []);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('No dashboard shortcuts'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('No dashboard shortcuts'), findsOneWidget);
    expect(
      find.text('Open App options to add shortcuts back.'),
      findsOneWidget,
    );
    expect(
      (await repository.loadCustomization()).dashboardShortcutIds,
      isEmpty,
    );
  });

  testWidgets('updates accessibility preferences from app options', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('App options'));
    await tester.tap(find.text('App options'));
    await tester.pumpAndSettle();

    final pageScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Reduced motion'),
      220,
      scrollable: pageScrollable,
    );
    await tester.tap(find.text('Reduced motion'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('High contrast'),
      220,
      scrollable: pageScrollable,
    );
    await tester.tap(find.text('High contrast'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Larger app text'),
      220,
      scrollable: pageScrollable,
    );
    await tester.tap(find.text('Larger app text'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Compact lists'),
      220,
      scrollable: pageScrollable,
    );
    await tester.tap(find.text('Compact lists'));
    await tester.pumpAndSettle();

    final customization = await repository.loadCustomization();
    expect(customization.reducedMotion, isTrue);
    expect(customization.highContrast, isTrue);
    expect(customization.largeText, isTrue);
    expect(customization.compactLists, isTrue);
  });

  testWidgets('shows upload-first import setup and PluralKit live fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();

    expect(find.text('Import a file'), findsOneWidget);
    expect(find.text('Choose file'), findsOneWidget);
    expect(find.text('Service'), findsOneWidget);
    expect(find.text('Simply Plural'), findsOneWidget);
    expect(find.text('About Simply Plural imports'), findsOneWidget);
    expect(find.text('Preview before writing'), findsNothing);
    expect(find.text('Review matches'), findsNothing);
    await tester.ensureVisible(
      find.byKey(const ValueKey('import-plan-details')),
    );
    await tester.tap(find.byKey(const ValueKey('import-plan-details')));
    await tester.pumpAndSettle();
    expect(find.text('Review matches'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PluralKit live').last);
    await tester.pumpAndSettle();

    expect(find.text('pk;token'), findsOneWidget);
    expect(find.text('About PluralKit live imports'), findsOneWidget);
    expect(find.text('needs network'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenPlural').last);
    await tester.pumpAndSettle();

    expect(find.text('About OpenPlural imports'), findsOneWidget);
    expect(find.text('offline preview'), findsOneWidget);
  });

  testWidgets('back from import page returns to dashboard', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    expect(find.text('Import a file'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Currently fronting'), findsOneWidget);
    expect(find.text('Choose file'), findsNothing);
  });

  testWidgets('back returns to the previous section instead of dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.tap(find.text('Members').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text('Import a file'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Import a file'), findsNothing);
    expect(find.text('No members saved locally'), findsOneWidget);
  });

  testWidgets('back from paste JSON sheet closes the sheet safely', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();

    expect(find.text('Paste JSON'), findsOneWidget);
    expect(
      find.text('Paste up to 32 MiB. Larger exports need a file.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('paste-import-json-field')),
          )
          .maxLength,
      isNull,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Paste JSON'), findsNothing);
    expect(find.text('Import a file'), findsOneWidget);
  });

  testWidgets('invalid pasted JSON reports parsing failure', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      'this is not json {{',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Could not parse JSON'));
    expect(find.textContaining('Preview ready'), findsNothing);
    expect(find.textContaining('Could not parse JSON'), findsWidgets);
  });

  testWidgets('paste keeps complete JSON at and beyond 256 KiB', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? pasted;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  pasted = await showPasteImportJsonSheet(context),
              child: const Text('Open paste'),
            ),
          ),
        ),
      ),
    );
    const prefix = '{"members":[{"id":"m1","name":"Iris"}],"padding":"';
    const suffix = '"}';
    for (final size in [262143, 262144, 262145, 310 * 1024]) {
      await tester.tap(find.text('Open paste'));
      await tester.pumpAndSettle();
      final fullText =
          '$prefix${List.filled(size - prefix.length - suffix.length, 'x').join()}$suffix';
      await tester.enterText(
        find.byKey(const ValueKey('paste-import-json-field')),
        fullText,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('paste-import-json-field')),
            )
            .controller!
            .text
            .length,
        size,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
      await tester.pumpAndSettle();
      expect(pasted, fullText);
      expect(
        previewImportText(
          fileName: 'pasted-import.json',
          text: pasted!,
          selectedSource: ImportSource.simplyPlural,
        ).counts['members'],
        1,
      );
    }
  });

  testWidgets('native archive asks before replacing the system profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      '{"format":"pluris_haven.local_archive","version":1,"system":{"id":"local-system","name":"Imported"},"members":[{"id":"m1","display_name":"Iris"}]}',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    expect(
      find.textContaining('Updating matches replaces your local profile'),
      findsWidgets,
    );
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(
      tester,
      find.textContaining('This archive includes a system profile'),
    );
    expect(
      find.textContaining('Updating matches replaces your local profile'),
      findsWidgets,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(repository._backgroundJobs, isEmpty);
  });

  testWidgets('identical archive profile does not raise a conflict', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    repository.portablePreferenceValues['theme_mode'] = 'dark';
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      '{"format":"pluris_haven.local_archive","version":1,"system":{"id":"local-system","name":"Local system"},"preferences":[{"key":"theme_mode","value":"dark"}]}',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(tester, find.text('Import complete.'));
    expect(find.text('Conflicts found'), findsNothing);
    expect(repository._backgroundJobs, hasLength(1));
  });

  testWidgets('archived member identity still requires an import choice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository.seedMember(
      const MemberSummary(
        id: 'archived-member',
        displayName: 'Kai',
        archived: true,
      ),
    );
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(
      find.byType(DropdownButtonFormField<ImportConflictStrategy>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create new records').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'format': 'pluris_haven.local_archive',
        'version': 1,
        'system': {'id': 'local-system', 'name': 'Local system'},
        'members': [
          {'id': 'archived-member', 'display_name': 'Kai renamed'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(importButton);
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(tester, find.text('Conflicts found'));
    expect(
      find.textContaining(
        'This Pluris Haven archive import matches existing local data: 1 member.',
      ),
      findsOneWidget,
    );
    expect(find.text('Create duplicates'), findsNothing);
    await tester.tap(find.text('Skip matches'));
    await _pumpUntilFound(tester, find.text('Import complete.'));
    expect(find.text('Import complete: 1 member.'), findsNothing);
  });

  testWidgets('matching front history IDs cannot be silently duplicated', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository._frontHistory = [
      FrontHistoryEntry(
        id: 'front-existing',
        label: 'Kai',
        startedAt: DateTime.utc(2026, 10, 1),
      ),
    ];
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'format': 'pluris_haven.local_archive',
        'version': 1,
        'system': {'id': 'local-system', 'name': 'Local system'},
        'fronts': [
          {'id': 'front-existing', 'started_at': '2026-10-01T00:00:00Z'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(importButton);
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(tester, find.text('Conflicts found'));
    expect(find.textContaining('1 front-history entry'), findsOneWidget);
    expect(find.text('Create duplicates'), findsNothing);
    expect(repository._backgroundJobs, isEmpty);
  });

  testWidgets('distinct group IDs do not conflict just because names match', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    repository._groups = const [GroupSummary(id: 'old-group', name: 'Family')];
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'format': 'pluris_haven.local_archive',
        'version': 1,
        'system': {'id': 'local-system', 'name': 'Local system'},
        'groups': [
          {'id': 'new-group', 'name': 'Family'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    expect(find.textContaining('Preview ready: 1 group.'), findsOneWidget);
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(importButton);
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(tester, find.text('Import complete.'));
    expect(find.text('Conflicts found'), findsNothing);
  });

  testWidgets('changed archive preferences require a conflict choice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    repository.portablePreferenceValues['theme_mode'] = 'dark';
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'format': 'pluris_haven.local_archive',
        'version': 1,
        'system': {'id': 'local-system', 'name': 'Local system'},
        'preferences': [
          {'key': 'theme_mode', 'value': 'light'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    final importButton = find.byKey(const ValueKey('import-archive-button'));
    await tester.scrollUntilVisible(
      importButton,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(importButton);
    await tester.pumpAndSettle();
    await tester.tap(importButton);
    await _pumpUntilFound(tester, find.text('Conflicts found'));

    expect(find.textContaining('Some app preferences differ'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(repository._backgroundJobs, isEmpty);
  });

  testWidgets('opens failed import job details and copies full error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    repository.seedBackgroundJob(
      BackgroundJobSummary(
        id: 'failed-import',
        type: 'import_archive',
        status: 'failed',
        source: 'simplyPlural',
        fileName: 'simplyplural.json',
        error: 'SqliteException(787): FOREIGN KEY constraint failed\nline 2',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026, 1, 1, 1),
      ),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    final pageScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('simplyplural.json'),
      240,
      scrollable: pageScrollable,
      maxScrolls: 30,
    );
    await tester.ensureVisible(find.text('simplyplural.json'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('simplyplural.json'));
    await tester.pumpAndSettle();

    expect(find.text('Archive import'), findsOneWidget);
    expect(find.text('Simply Plural'), findsWidgets);
    expect(find.text('Error'), findsOneWidget);
    expect(find.textContaining('FOREIGN KEY constraint failed'), findsWidgets);

    await tester.tap(find.text('Copy full'));
    await tester.pumpAndSettle();

    expect(find.text('Full error copied'), findsOneWidget);
  });

  testWidgets('pasted import and preview survive visiting another section', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);
    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    const archive = '{"members":[{"_id":"sp-member-1","name":"Iris"}]}';
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      archive,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));

    await openDrawerSection(tester, 'Members');
    await openDrawerSection(tester, 'Import / Export');
    expect(find.textContaining('Preview ready'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Preview ready: 1 member(?:,|\.)')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('paste-import-json-field')),
          )
          .controller
          ?.text,
      archive,
    );
  });

  testWidgets('pasted JSON creates an import preview', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    final pageScrollable = find.byType(Scrollable).first;
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'members': [
          {'_id': 'sp-member-1', 'name': 'Iris'},
        ],
        'securityLogs': [
          {'_id': 'log-1', 'action': 'login'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Preview ready'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Preview ready: 1 member(?:,|\.)')),
      findsOneWidget,
    );
    expect(find.textContaining('preserved source collection'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('restore-rehearsal-button')),
      240,
      scrollable: pageScrollable,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('restore-rehearsal-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-rehearsal-button')));
    await _pumpUntilFound(tester, find.text('Restore test passed'));

    expect(find.text('Restore test passed'), findsOneWidget);
    final rehearsedArchive = jsonDecode(
      repository.lastRehearsedArchiveJson!,
    ) as Map<String, dynamic>;
    expect(rehearsedArchive['raw_payloads'], isEmpty);
    expect(
      find.textContaining('Nothing was written to your app data'),
      findsOneWidget,
    );
    expect(find.text('member: 1'), findsWidgets);
    final restoreLabel = tester
        .getSemantics(find.byType(RestoreRehearsalResult))
        .label;
    expect(restoreLabel, contains('Checked: member: 1'));
    expect(restoreLabel, isNot(contains('..')));
    expect(restoreLabel, isNot(contains('import_records')));
    await tester.scrollUntilVisible(
      find.text('Import'),
      240,
      scrollable: pageScrollable,
    );
    expect(find.text('Import'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Refresh preview'),
      -240,
      scrollable: pageScrollable,
    );
    await tester.tap(find.text('Refresh preview'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Preview ready'), findsOneWidget);
  });

  testWidgets('switching to PluralKit live keeps pasted input isolated', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeHavenRepository(_testHomeSnapshot);
    addTearDown(repository.close);

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'members': [
          {'_id': 'sp-member-1', 'name': 'Iris'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    expect(find.text('pasted-import.json'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('paste-import-json-field')),
          )
          .controller!
          .text,
      contains('sp-member-1'),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PluralKit live').last);
    await tester.pumpAndSettle();
    expect(find.text('pasted-import.json'), findsNothing);
    expect(find.textContaining('Preview ready'), findsNothing);
    final previewButton = find.widgetWithText(OutlinedButton, 'Preview import');
    expect(tester.widget<OutlinedButton>(previewButton).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('pluralkit-token-field')),
      'pk;test-token',
    );
    await tester.pump();
    expect(tester.widget<OutlinedButton>(previewButton).onPressed, isNotNull);

    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simply Plural').last);
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    expect(find.text('pasted-import.json'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PluralKit live').last);
    await tester.pumpAndSettle();
    expect(find.text('pasted-import.json'), findsNothing);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('pluralkit-token-field')),
          )
          .controller!
          .text,
      'pk;test-token',
    );

    await openDrawerSection(tester, 'Members');
    await openDrawerSection(tester, 'Import / Export');
    expect(find.text('pasted-import.json'), findsOneWidget);
    expect(find.textContaining('Preview ready'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-source-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PluralKit live').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('pluralkit-token-field')),
          )
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('detects renamed import members by their mapped source ID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 1,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    repository.seedMember(
      const MemberSummary(
        id: 'simplyplural_file-member-sp-member-1',
        displayName: 'Old name',
      ),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();
    await openDrawerSection(tester, 'Import / Export');
    final pageScrollable = find.byType(Scrollable).first;
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      jsonEncode({
        'members': [
          {'_id': 'sp-member-1', 'name': 'Renamed member'},
        ],
      }),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('import-archive-button')),
      240,
      scrollable: pageScrollable,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('import-archive-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-archive-button')));
    await _pumpUntilFound(tester, find.text('Conflicts found'));

    expect(find.text('Conflicts found'), findsOneWidget);
    expect(
      find.textContaining(
        'This Simply Plural import matches existing local data: 1 member.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('pasted encrypted archive decrypts before preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);

    late String recoveryPassphrase;
    final encrypted = (await tester.runAsync(() async {
      final recoveryCode = await generateArchiveRecoveryCode();
      recoveryPassphrase = recoveryCode.value;
      return encryptArchiveJson(
        archiveJson: jsonEncode({
          'format': 'pluris_haven.local_archive',
          'version': 1,
          'members': [
            {'id': 'member-1', 'display_name': 'Iris'},
          ],
        }),
        recoveryCode: recoveryCode,
      );
    }))!;

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paste-import-json-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('paste-import-json-field')),
      encrypted,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Preview import'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('import-passphrase-field')),
      findsOneWidget,
    );
    expect(find.textContaining('Encrypted archive loaded'), findsOneWidget);

    final importField = find.byKey(const ValueKey('import-passphrase-field'));
    final visibilityButton = find.byKey(
      const ValueKey('import-passphrase-visibility-button'),
    );
    expect(tester.widget<TextField>(importField).obscureText, isTrue);
    await tester.tap(visibilityButton);
    await tester.pump();
    expect(tester.widget<TextField>(importField).obscureText, isFalse);
    expect(find.byTooltip('Hide recovery code or password'), findsOneWidget);
    await tester.tap(visibilityButton);
    await tester.pump();
    expect(tester.widget<TextField>(importField).obscureText, isTrue);

    await tester.enterText(
      find.byKey(const ValueKey('import-passphrase-field')),
      recoveryPassphrase,
    );
    await tester.tap(find.text('Refresh preview'));
    await _pumpUntilFound(tester, find.textContaining('Preview ready'));

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Preview ready'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Preview ready: 1 member(?:,|\.)')),
      findsOneWidget,
    );

    await openDrawerSection(tester, 'Dashboard');
    await openDrawerSection(tester, 'Import / Export');
    final passphraseField = tester.widget<TextField>(
      find.byKey(const ValueKey('import-passphrase-field')),
    );
    expect(passphraseField.controller!.text, isEmpty);
    expect(passphraseField.obscureText, isTrue);
    expect(find.textContaining('Preview ready'), findsNothing);
    expect(find.text('Before importing'), findsOneWidget);
    expect(find.text('no records found'), findsNothing);
    expect(find.text('Copy full'), findsNothing);
    expect(
      find.textContaining('Enter the recovery code or password'),
      findsWidgets,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('import-archive-button')),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('builds a local archive from import export', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
    );
    addTearDown(repository.close);
    await repository.saveMember(const MemberDraft(displayName: 'Iris'));
    await repository.saveGroup(const GroupDraft(name: 'Caretakers'));
    await repository.saveNote(
      const NoteDraft(title: 'Grounding', body: 'Water'),
    );

    String? copiedArchive;
    const clipboardChannel = MethodChannel(
      'works.endoftime.plurishaven/clipboard',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(clipboardChannel, (call) async {
          expect(call.method, 'copySensitive');
          copiedArchive =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(clipboardChannel, null),
    );

    await tester.pumpWidget(PlurisHavenApp(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.text('Import / Export'));
    await tester.tap(find.text('Import / Export'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Export local archive'), 240);
    await tester.ensureVisible(find.text('Export local archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export local archive'));
    await tester.pumpAndSettle();

    expect(find.text('Local archive'), findsOneWidget);
    expect(find.text('Save JSON file'), findsOneWidget);
    expect(find.text('Copy JSON'), findsOneWidget);
    expect(find.textContaining('Unencrypted JSON export'), findsOneWidget);
    expect(
      find.text(
        'Archive contents are hidden here for privacy. Save the JSON file to inspect it.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('pluris_haven.local_archive'), findsNothing);
    expect(find.textContaining('Caretakers'), findsNothing);

    await tester.tap(find.text('Copy JSON'));
    await tester.pumpAndSettle();
    expect(find.text('Copy unencrypted archive?'), findsOneWidget);
    expect(
      find.textContaining('Clipboard history, keyboards, and other apps'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy JSON'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy unencrypted archive'));
    await tester.pumpAndSettle();
    expect(find.text('Archive copied'), findsOneWidget);
    expect(copiedArchive, contains('pluris_haven.local_archive'));

    await tester.tap(find.text('Save JSON file'));
    await tester.pumpAndSettle();
    expect(find.text('Save unencrypted archive?'), findsOneWidget);
    expect(
      find.textContaining('Anyone who gets this file can read your local data'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.text('Local archive'))).pop();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Encrypted export'), 240);
    await tester.tap(find.text('Encrypted export'));
    await tester.pumpAndSettle();

    expect(find.text('Encrypted export'), findsWidgets);
    expect(
      find.byKey(const ValueKey('encrypted-export-passphrase-field')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('save-encrypted-archive-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Generate a recovery code first.'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('generate-archive-passphrase-button')),
    );
    await tester.pumpAndSettle();
    final passphraseField = tester.widget<TextField>(
      find.byKey(const ValueKey('encrypted-export-passphrase-field')),
    );
    final confirmationField = tester.widget<TextField>(
      find.byKey(const ValueKey('encrypted-export-confirm-field')),
    );
    expect(passphraseField.controller!.text, isNotEmpty);
    expect(passphraseField.readOnly, isTrue);
    expect(confirmationField.controller!.text, isEmpty);
    expect(passphraseField.obscureText, isFalse);
    expect(
      find.text(
        'Save this code in your password manager, then re-enter it below.',
      ),
      findsOneWidget,
    );
    final priorClipboard = copiedArchive;
    await tester.tap(
      find.byKey(const ValueKey('copy-archive-recovery-code-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Clipboard history and other apps may keep this code',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(copiedArchive, priorClipboard);
    await tester.tap(
      find.byKey(const ValueKey('copy-archive-recovery-code-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Copy recovery code'));
    await tester.pumpAndSettle();
    expect(copiedArchive, passphraseField.controller!.text);
    expect(find.textContaining('Recovery code copied.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('encrypted-export-confirm-field')),
      'not-the-generated-code',
    );
    await tester.tap(
      find.byKey(const ValueKey('save-encrypted-archive-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recovery codes do not match.'), findsOneWidget);
    expect(find.text('Save encrypted file'), findsOneWidget);
  });

  testWidgets('offers file saving when a local archive is too large to copy', (
    tester,
  ) async {
    final repository = FakeHavenRepository(
      const HomeSnapshot(
        systemName: 'Local system',
        memberCount: 0,
        groupCount: 0,
        noteCount: 0,
        frontHistoryCount: 0,
        currentFrontLabel: null,
      ),
      localArchiveJson: '{"records":"${List.filled(512 * 1024, 'a').join()}"}',
    );
    addTearDown(repository.close);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: LocalArchiveSheet(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('copy-local-archive-button')),
          )
          .onPressed,
      isNull,
    );
    expect(
      find.text(
        'This archive is too large to copy reliably. Save it as a JSON file instead.',
      ),
      findsOneWidget,
    );
  });
}

final class _WidgetSecureValueStore implements SecureValueStore {
  final _values = <String, String>{};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

final class _WidgetProvisioningStore implements MasterKeyProvisioningStore {
  bool _provisioned = false;

  @override
  Future<bool> isProvisioned() async => _provisioned;

  @override
  Future<void> markProvisioned() async => _provisioned = true;
}

Future<void> openDrawerSection(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
  final labelFinder = find.descendant(
    of: find.byType(Drawer),
    matching: find.text(label),
  );
  if (!tester.any(labelFinder)) {
    await tester.scrollUntilVisible(
      labelFinder,
      120,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(labelFinder.last);
  await tester.pumpAndSettle();
  await tester.tap(labelFinder.last);
  await tester.pumpAndSettle();
}

Future<void> openDashboardFrontHistory(WidgetTester tester) async {
  final target = find.text('Front History');
  if (!tester.any(target)) {
    await tester.scrollUntilVisible(
      target,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

class FakeHavenRepository implements HavenRepository {
  FakeHavenRepository(
    this._snapshot, {
    this.emitCustomizationOnWatch = true,
    this._localArchiveJson,
  }) {
    _controller = StreamController<HomeSnapshot>.broadcast(sync: true);
    _customizationController = StreamController<AppCustomization>.broadcast(
      sync: true,
    );
    _membersController = StreamController<List<MemberSummary>>.broadcast(
      sync: true,
      onListen: () => _membersController.add(_members),
    );
    _currentFrontMembersController =
        StreamController<List<MemberSummary>>.broadcast(
          sync: true,
          onListen: () =>
              _currentFrontMembersController.add(_currentFrontMembers()),
        );
    _groupsController = StreamController<List<GroupSummary>>.broadcast(
      sync: true,
      onListen: () => _emitGroups(),
    );
    _privacyBucketsController =
        StreamController<List<PrivacyBucketSummary>>.broadcast(
          sync: true,
          onListen: () => _privacyBucketsController.add(_privacyBuckets),
        );
    _notesController = StreamController<List<NoteSummary>>.broadcast(
      sync: true,
      onListen: () => _notesController.add(_notes),
    );
    _messagesController = StreamController<List<MessageSummary>>.broadcast(
      sync: true,
      onListen: () => _messagesController.add(_messages),
    );
    _chatCategoriesController =
        StreamController<List<ChatCategorySummary>>.broadcast(
          sync: true,
          onListen: () => _chatCategoriesController.add(_chatCategories),
        );
    _chatChannelsController =
        StreamController<List<ChatChannelSummary>>.broadcast(
          sync: true,
          onListen: () => _chatChannelsController.add(_chatChannels),
        );
    _remindersController = StreamController<List<ReminderSummary>>.broadcast(
      sync: true,
      onListen: () => _remindersController.add(_reminders),
    );
    _customFieldsController =
        StreamController<List<CustomFieldSummary>>.broadcast(
          sync: true,
          onListen: () => _customFieldsController.add(_customFields),
        );
    _customFieldValuesController =
        StreamController<List<CustomFieldValueSummary>>.broadcast(
          sync: true,
          onListen: () => _customFieldValuesController.add(_customFieldValues),
        );
    _pollsController = StreamController<List<PollSummary>>.broadcast(
      sync: true,
      onListen: () => _pollsController.add(_polls),
    );
    _notificationEventsController =
        StreamController<List<NotificationEventSummary>>.broadcast(
          sync: true,
          onListen: () =>
              _notificationEventsController.add(_notificationEvents),
        );
    _frontHistoryController =
        StreamController<List<FrontHistoryEntry>>.broadcast(sync: true);
    _backgroundJobsController =
        StreamController<List<BackgroundJobSummary>>.broadcast(
          sync: true,
          onListen: () => _backgroundJobsController.add(_backgroundJobs),
        );
    _namedFrontsController = StreamController<List<NamedFront>>.broadcast(
      sync: true,
      onListen: () => _namedFrontsController.add(_namedFronts),
    );
    _tagsController = StreamController<List<Tag>>.broadcast(
      sync: true,
      onListen: () => _tagsController.add(_tags),
    );
    _memberTagsController =
        StreamController<Map<String, List<String>>>.broadcast(
          sync: true,
          onListen: () => _memberTagsController.add(_memberTagIds),
        );
    _journalsController = StreamController<List<JournalEntry>>.broadcast(
      sync: true,
      onListen: () => _journalsController.add(_journals),
    );
  }

  void seedMember(MemberSummary member) {
    _members = [..._members, member];
    _emitMembers();
  }

  HomeSnapshot _snapshot;
  final bool emitCustomizationOnWatch;
  final String? _localArchiveJson;
  AppCustomization _customization = AppCustomization.defaults;
  List<MemberSummary> _members = const [];
  Stream<List<MemberSummary>>? membersWatchOverride;
  Completer<void>? deletedMembersWatchGate;
  List<MemberSummary> _deletedMembers = const [];
  List<GroupSummary> _groups = const [];
  List<PrivacyBucketSummary> _privacyBuckets = const [];
  List<NoteSummary> _notes = const [];
  List<MessageSummary> _messages = const [];
  List<ChatCategorySummary> _chatCategories = const [];
  List<ChatChannelSummary> _chatChannels = const [];
  List<ReminderSummary> _reminders = const [];
  bool failReminderSave = false;
  Completer<void>? reminderSaveGate;
  List<CustomFieldSummary> _customFields = const [];
  List<CustomFieldValueSummary> _customFieldValues = const [];
  List<PollSummary> _polls = const [];
  List<NotificationEventSummary> _notificationEvents = const [];
  List<FrontHistoryEntry> _frontHistory = const [];
  List<BackgroundJobSummary> _backgroundJobs = const [];
  List<NamedFront> _namedFronts = const [];
  List<Tag> _tags = const [];
  List<JournalEntry> _journals = const [];
  List<String> _currentFrontMemberIds = const [];
  List<String> _currentCustomFrontLabels = const [];
  String? lastRehearsedArchiveJson;
  final Map<String, List<String>> _namedFrontMembers = {};
  Map<String, List<String>> _memberTagIds = const {};
  late final StreamController<HomeSnapshot> _controller;
  late final StreamController<AppCustomization> _customizationController;
  late final StreamController<List<MemberSummary>> _membersController;
  late final StreamController<List<MemberSummary>>
  _currentFrontMembersController;
  late final StreamController<List<GroupSummary>> _groupsController;
  late final StreamController<List<PrivacyBucketSummary>>
  _privacyBucketsController;
  late final StreamController<List<NoteSummary>> _notesController;
  late final StreamController<List<MessageSummary>> _messagesController;
  late final StreamController<List<ChatCategorySummary>>
  _chatCategoriesController;
  late final StreamController<List<ChatChannelSummary>> _chatChannelsController;
  late final StreamController<List<ReminderSummary>> _remindersController;
  late final StreamController<List<CustomFieldSummary>> _customFieldsController;
  late final StreamController<List<CustomFieldValueSummary>>
  _customFieldValuesController;
  late final StreamController<List<PollSummary>> _pollsController;
  late final StreamController<List<NotificationEventSummary>>
  _notificationEventsController;
  late final StreamController<List<FrontHistoryEntry>> _frontHistoryController;
  late final StreamController<List<BackgroundJobSummary>>
  _backgroundJobsController;
  late final StreamController<List<NamedFront>> _namedFrontsController;
  late final StreamController<List<Tag>> _tagsController;
  late final StreamController<Map<String, List<String>>> _memberTagsController;
  late final StreamController<List<JournalEntry>> _journalsController;

  void seedBackgroundJob(BackgroundJobSummary job) {
    _backgroundJobs = [job, ..._backgroundJobs];
    _backgroundJobsController.add(_backgroundJobs);
  }

  @override
  Stream<HomeSnapshot> watchHomeSnapshot() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  @override
  Stream<List<MemberSummary>> watchMembers({
    bool includeArchived = false,
    bool includeCustomFronts = false,
    bool listOnly = false,
  }) async* {
    final override = membersWatchOverride;
    if (override != null) {
      yield* override;
      return;
    }
    List<MemberSummary> filtered(List<MemberSummary> members) {
      return [
        for (final member in members)
          if ((includeArchived || !member.archived) &&
              (includeCustomFronts || !member.isCustomFront))
            member,
      ];
    }

    yield List.unmodifiable(filtered(_members));
    await for (final members in _membersController.stream) {
      yield List.unmodifiable(filtered(members));
    }
  }

  @override
  Stream<List<MemberSummary>> watchDeletedMembers({
    bool listOnly = false,
  }) async* {
    if (deletedMembersWatchGate case final gate?) await gate.future;
    yield List.unmodifiable(_deletedMembers);
    await for (final _ in _membersController.stream) {
      yield List.unmodifiable(_deletedMembers);
    }
  }

  @override
  Stream<List<MemberSummary>> watchCurrentFrontMembers() async* {
    yield List.unmodifiable(_currentFrontMembers());
    await for (final members in _currentFrontMembersController.stream) {
      yield List.unmodifiable(members);
    }
  }

  @override
  Stream<List<GroupSummary>> watchGroups() async* {
    yield List.unmodifiable(_groupsWithCounts());
    await for (final groups in _groupsController.stream) {
      yield List.unmodifiable(groups);
    }
  }

  @override
  Stream<List<PrivacyBucketSummary>> watchPrivacyBuckets() {
    return _privacyBucketsController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<NoteSummary>> watchNotes() {
    return _notesController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<MessageSummary>> watchMessages() {
    return _messagesController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<MessageSummary>> watchDeletedMessages() => const Stream.empty();

  @override
  Stream<List<ChatCategorySummary>> watchChatCategories() async* {
    yield List.unmodifiable(_chatCategories);
    await for (final categories in _chatCategoriesController.stream) {
      yield List.unmodifiable(categories);
    }
  }

  @override
  Stream<List<ChatChannelSummary>> watchChatChannels({
    bool includeArchived = false,
  }) async* {
    yield List.unmodifiable(_chatChannels);
    await for (final channels in _chatChannelsController.stream) {
      yield List.unmodifiable(channels);
    }
  }

  @override
  Stream<List<ReminderSummary>> watchReminders() {
    return _remindersController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<CustomFieldSummary>> watchCustomFields() {
    return _customFieldsController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<CustomFieldValueSummary>> watchCustomFieldValues({
    String? fieldId,
    String? memberId,
  }) {
    return _customFieldValuesController.stream.map(
      (values) => List.unmodifiable([
        for (final value in values)
          if ((fieldId == null || value.fieldId == fieldId) &&
              (memberId == null || value.memberId == memberId))
            value,
      ]),
    );
  }

  @override
  Stream<List<PollSummary>> watchPolls() {
    return _pollsController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<NotificationEventSummary>> watchNotificationEvents() {
    return _notificationEventsController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<FrontHistoryEntry>> watchFrontHistory() async* {
    yield List.unmodifiable(_frontHistory);
    await for (final entries in _frontHistoryController.stream) {
      yield List.unmodifiable(entries);
    }
  }

  @override
  Stream<List<BackgroundJobSummary>> watchBackgroundJobs() {
    return _backgroundJobsController.stream.map(List.unmodifiable);
  }

  @override
  Stream<List<RetainedImportPayloadSummary>> watchRetainedImportPayloads() {
    return Stream.value(const []);
  }

  @override
  Future<void> deleteRetainedImportPayloads(String importRecordId) async {}

  @override
  Stream<AppCustomization> watchCustomization() async* {
    if (emitCustomizationOnWatch) yield _customization;
    yield* _customizationController.stream;
  }

  void emitCustomization() => _customizationController.add(_customization);

  @override
  Future<AppCustomization> loadCustomization() async => _customization;

  final portablePreferenceValues = <String, String>{};

  @override
  Future<bool> hasPortablePreferenceConflict(
    Map<String, String> imported,
  ) async {
    return imported.entries.any(
      (entry) =>
          portablePreferenceValues.containsKey(entry.key) &&
          portablePreferenceValues[entry.key] != entry.value,
    );
  }

  @override
  Future<void> setThemeMode(HavenThemeMode mode) async {
    _customization = _customization.copyWith(themeMode: mode);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setVisualTheme(HavenVisualTheme theme) async {
    _customization = _customization.copyWith(visualTheme: theme);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setNavigationLayout(HavenNavigationLayout layout) async {
    _customization = _customization.copyWith(navigationLayout: layout);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setFontFamily(HavenFontFamily family) async {
    _customization = _customization.copyWith(fontFamily: family);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setAccentColor(HavenAccentColor color) async {
    _customization = _customization.copyWith(
      accentColor: color,
      customAccentHex: null,
    );
    _customizationController.add(_customization);
  }

  @override
  Future<void> setCustomAccentColor(String? colorHex) async {
    _customization = _customization.copyWith(customAccentHex: colorHex);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setAppearanceOverrides(
    HavenAppearanceOverrides overrides,
  ) async {
    _customization = _customization.copyWith(appearance: overrides);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setCompactDashboard(bool compact) async {
    _customization = _customization.copyWith(compactDashboard: compact);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setShowDashboardSubtitles(bool show) async {
    _customization = _customization.copyWith(showDashboardSubtitles: show);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setReducedMotion(bool reduced) async {
    _customization = _customization.copyWith(reducedMotion: reduced);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setFrontStatusNotification(bool enabled) async {
    _customization = _customization.copyWith(frontStatusNotification: enabled);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setFrontStatusShowOnLockScreen(bool showOnLockScreen) async {
    _customization = _customization.copyWith(
      frontStatusShowOnLockScreen: showOnLockScreen,
    );
    _customizationController.add(_customization);
  }

  @override
  Future<void> setFrontStatusRevealMemberName(bool revealMemberName) async {
    _customization = _customization.copyWith(
      frontStatusRevealMemberName: revealMemberName,
    );
    _customizationController.add(_customization);
  }

  @override
  Future<void> setScreenshotBlockingEnabled(bool enabled) async {
    _customization = _customization.copyWith(
      screenshotBlockingEnabled: enabled,
    );
    _customizationController.add(_customization);
  }

  @override
  Future<void> setAppLockEnabled(bool enabled) async {
    _customization = _customization.copyWith(appLockEnabled: enabled);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setHighContrast(bool highContrast) async {
    _customization = _customization.copyWith(highContrast: highContrast);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setLargeText(bool largeText) async {
    _customization = _customization.copyWith(largeText: largeText);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setCompactLists(bool compact) async {
    _customization = _customization.copyWith(compactLists: compact);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setFrontAction(HavenFrontAction action) async {
    _customization = _customization.copyWith(frontAction: action);
    _customizationController.add(_customization);
  }

  @override
  Future<void> setDashboardShortcutIds(List<String> shortcutIds) async {
    _customization = _customization.copyWith(
      dashboardShortcutIds: shortcutIds,
      dashboardShortcutOrderIds: [
        ...shortcutIds,
        for (final id in _customization.dashboardShortcutOrderIds)
          if (!shortcutIds.contains(id)) id,
      ],
    );
    _customizationController.add(_customization);
  }

  @override
  Future<void> setBottomNavigationShortcutIds(List<String> shortcutIds) async {
    _customization = _customization.copyWith(
      bottomNavigationShortcutIds: shortcutIds.take(3).toList(),
    );
    _customizationController.add(_customization);
  }

  @override
  Future<Uint8List?> readAvatar(String reference) async => null;

  @override
  Future<void> setLanguageCode(String languageCode) async {
    _customization = _customization.copyWith(languageCode: languageCode);
    _customizationController.add(_customization);
  }

  @override
  Future<void> updateSystemProfile(SystemProfileDraft draft) async {
    _snapshot = HomeSnapshot(
      systemName: draft.name.trim(),
      memberCount: _snapshot.memberCount,
      groupCount: _snapshot.groupCount,
      noteCount: _snapshot.noteCount,
      frontHistoryCount: _snapshot.frontHistoryCount,
      currentFrontLabel: _snapshot.currentFrontLabel,
      systemColorHex: draft.colorHex,
      systemAvatarUrl: draft.avatarUrl,
      systemDescription: draft.description,
    );
    _controller.add(_snapshot);
  }

  @override
  Future<void> setDashboardShortcutVisible(String shortcutId, bool visible) {
    final visibleIds = _customization.dashboardShortcutIds.toSet();
    final order = _customization.dashboardShortcutOrderIds.toList();
    if (!order.contains(shortcutId)) order.add(shortcutId);
    if (visible) {
      visibleIds.add(shortcutId);
    } else {
      visibleIds.remove(shortcutId);
    }
    _customization = _customization.copyWith(
      dashboardShortcutIds: [
        for (final id in order)
          if (visibleIds.contains(id)) id,
      ],
      dashboardShortcutOrderIds: order,
    );
    _customizationController.add(_customization);
    return Future.value();
  }

  @override
  Future<void> moveDashboardShortcut(String shortcutId, int delta) {
    final ids = _customization.dashboardShortcutIds;
    final index = ids.indexOf(shortcutId);
    if (index == -1 || delta == 0) {
      return Future.value();
    }
    final newIndex = (index + delta).clamp(0, ids.length - 1);
    if (newIndex == index) {
      return Future.value();
    }
    final order = _customization.dashboardShortcutOrderIds.toList();
    order.remove(shortcutId);
    final neighbourIndex = order.indexOf(ids[newIndex]);
    order.insert(delta < 0 ? neighbourIndex : neighbourIndex + 1, shortcutId);
    _customization = _customization.copyWith(
      dashboardShortcutIds: [
        for (final id in order)
          if (ids.contains(id)) id,
      ],
      dashboardShortcutOrderIds: order,
    );
    _customizationController.add(_customization);
    return Future.value();
  }

  @override
  Future<void> resetDashboardShortcuts() {
    _customization = _customization.copyWith(
      dashboardShortcutIds: defaultDashboardShortcutIds,
      dashboardShortcutOrderIds: defaultDashboardShortcutOrderIds,
    );
    _customizationController.add(_customization);
    return Future.value();
  }

  @override
  Future<void> setBottomNavigationShortcutVisible(
    String shortcutId,
    bool visible,
  ) {
    final ids = _customization.bottomNavigationShortcutIds.toList();
    final existingIndex = ids.indexOf(shortcutId);
    if (visible && existingIndex == -1 && ids.length < 3) {
      ids.add(shortcutId);
    } else if (!visible && existingIndex != -1) {
      ids.removeAt(existingIndex);
    }
    return setBottomNavigationShortcutIds(ids);
  }

  @override
  Future<void> moveBottomNavigationShortcut(String shortcutId, int delta) {
    final ids = _customization.bottomNavigationShortcutIds.toList();
    final index = ids.indexOf(shortcutId);
    if (index == -1 || delta == 0) return Future.value();
    final nextIndex = (index + delta).clamp(0, ids.length - 1);
    if (nextIndex == index) return Future.value();
    final id = ids.removeAt(index);
    ids.insert(nextIndex, id);
    return setBottomNavigationShortcutIds(ids);
  }

  @override
  Future<void> resetBottomNavigationShortcuts() {
    return setBottomNavigationShortcutIds(defaultBottomNavigationShortcutIds);
  }

  @override
  Future<void> saveMember(MemberDraft draft) async {
    final displayName = draft.displayName.trim();
    if (displayName.isEmpty) {
      return;
    }

    final groupIds = _normalizedFakeGroupIds(draft);
    final folderId =
        _nullIfBlank(draft.folderId) ?? _firstFakeGroupId(groupIds);
    _members = [
      ..._members,
      MemberSummary(
        id: 'fake-member-${_members.length + 1}',
        displayName: displayName,
        pronouns: _nullIfBlank(draft.pronouns),
        colorHex: _nullIfBlank(draft.colorHex),
        birthday: _nullIfBlank(draft.birthday),
        emoji: _nullIfBlank(draft.emoji),
        privacy: _nullIfBlank(draft.privacy),
        description: _nullIfBlank(draft.description),
        avatarUrl: _nullIfBlank(draft.avatarUrl),
        pluralKitId: _nullIfBlank(draft.pluralKitId),
        folderId: folderId,
        groupIds: groupIds.toList(growable: false),
      ),
    ];
    _emitMembers();
    _emitGroups();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> archiveMember(String memberId) async {
    _members = [
      for (final member in _members)
        if (member.id == memberId)
          MemberSummary(
            id: member.id,
            displayName: member.displayName,
            pronouns: member.pronouns,
            colorHex: member.colorHex,
            birthday: member.birthday,
            emoji: member.emoji,
            privacy: member.privacy,
            description: member.description,
            avatarUrl: member.avatarUrl,
            pluralKitId: member.pluralKitId,
            folderId: member.folderId,
            groupIds: member.groupIds,
            archived: true,
          )
        else
          member,
    ];
    _emitMembers();
    _emitGroups();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> updateMember(String memberId, MemberDraft draft) async {
    final displayName = draft.displayName.trim();
    if (displayName.isEmpty) {
      return;
    }

    final preserveGroups = draft.groupIds == null && draft.folderId == null;
    final groupIds = preserveGroups
        ? <String>{}
        : _normalizedFakeGroupIds(draft);
    final folderId = preserveGroups
        ? null
        : _nullIfBlank(draft.folderId) ?? _firstFakeGroupId(groupIds);
    _members = [
      for (final member in _members)
        if (member.id == memberId)
          MemberSummary(
            id: member.id,
            displayName: displayName,
            pronouns: _nullIfBlank(draft.pronouns),
            colorHex: _nullIfBlank(draft.colorHex),
            birthday: _nullIfBlank(draft.birthday),
            emoji: _nullIfBlank(draft.emoji),
            privacy: _nullIfBlank(draft.privacy),
            description: _nullIfBlank(draft.description),
            avatarUrl: _nullIfBlank(draft.avatarUrl),
            pluralKitId: _nullIfBlank(draft.pluralKitId),
            folderId: preserveGroups ? member.folderId : folderId,
            groupIds: preserveGroups
                ? member.groupIds
                : groupIds.toList(growable: false),
            archived: member.archived,
          )
        else
          member,
    ];
    _emitMembers();
    _emitGroups();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> restoreMember(String memberId) async {
    _members = [
      for (final member in _members)
        if (member.id == memberId)
          MemberSummary(
            id: member.id,
            displayName: member.displayName,
            pronouns: member.pronouns,
            colorHex: member.colorHex,
            birthday: member.birthday,
            emoji: member.emoji,
            privacy: member.privacy,
            description: member.description,
            avatarUrl: member.avatarUrl,
            pluralKitId: member.pluralKitId,
            folderId: member.folderId,
            groupIds: member.groupIds,
            archived: false,
          )
        else
          member,
    ];
    _emitMembers();
    _emitGroups();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> deleteMember(String memberId) async {
    _deletedMembers = [
      ..._deletedMembers,
      for (final member in _members)
        if (member.id == memberId) member,
    ];
    _members = [
      for (final member in _members)
        if (member.id != memberId) member,
    ];
    _emitMembers();
    _emitGroups();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> restoreDeletedMember(String memberId) async {
    _members = [
      ..._members,
      for (final member in _deletedMembers)
        if (member.id == memberId) member,
    ];
    _deletedMembers = [
      for (final member in _deletedMembers)
        if (member.id != memberId) member,
    ];
    _emitMembers();
    _emitSnapshot(memberCount: _visibleMembers.length);
  }

  @override
  Future<void> purgeMember(String memberId) async {
    _deletedMembers = [
      for (final member in _deletedMembers)
        if (member.id != memberId) member,
    ];
    _emitMembers();
  }

  @override
  Future<MemberDeletionImpact> previewMemberDeletion(String memberId) async =>
      const MemberDeletionImpact(
        groupLinks: 0,
        tagLinks: 0,
        namedFrontLinks: 0,
        privacyBucketLinks: 0,
        customFieldValues: 0,
        activeFrontSessions: 0,
        frontHistoryLinks: 0,
        notes: 0,
        messages: 0,
        journals: 0,
        reminderTriggers: 0,
      );

  @override
  Future<List<ReminderSummary>> setFrontMembers(List<String> memberIds) async {
    final ids = memberIds.toSet();
    final selected = _visibleMembers
        .where((member) => ids.contains(member.id))
        .toList(growable: false);

    if (selected.isEmpty) {
      await clearCurrentFront();
      return const [];
    }

    _currentFrontMemberIds = [for (final member in selected) member.id];
    _emitCurrentFrontMembers();
    _emitSnapshot(
      frontHistoryCount: _snapshot.frontHistoryCount + 1,
      currentFrontLabel: _currentFrontLabel(),
    );
    _addFrontHistoryEntry(_snapshot.currentFrontLabel!);
    return const [];
  }

  @override
  Future<void> endMemberFront(String memberId) async {
    await setFrontMembers([
      for (final id in _currentFrontMemberIds)
        if (id != memberId) id,
    ]);
  }

  @override
  Future<List<ReminderSummary>> addFrontMembers(List<String> memberIds) async {
    final ids = memberIds.toSet();
    final selected = _visibleMembers
        .where((member) => ids.contains(member.id))
        .where((member) => !_currentFrontMemberIds.contains(member.id))
        .toList(growable: false);
    if (selected.isEmpty) return const [];

    _currentFrontMemberIds = [
      ..._currentFrontMemberIds,
      for (final member in selected) member.id,
    ];
    _emitCurrentFrontMembers();
    _emitSnapshot(
      frontHistoryCount: _snapshot.frontHistoryCount + 1,
      currentFrontLabel: _currentFrontLabel(),
    );
    _addFrontHistoryEntry(_snapshot.currentFrontLabel!);
    return const [];
  }

  @override
  Future<void> updateFrontStatusNote(String frontId, String? statusNote) async {
    final normalized = _nullIfBlank(statusNote);
    _frontHistory = [
      for (final entry in _frontHistory)
        if (entry.id == frontId)
          FrontHistoryEntry(
            id: entry.id,
            label: entry.label,
            statusNote: normalized,
            startedAt: entry.startedAt,
            endedAt: entry.endedAt,
            memberIds: entry.memberIds,
          )
        else
          entry,
    ];
    _frontHistoryController.add(_frontHistory);
  }

  @override
  Future<void> saveFrontHistoryEntry(FrontHistoryDraft draft) async {
    _frontHistory = [
      FrontHistoryEntry(
        id: 'fake-front-${_frontHistory.length + 1}',
        label: _frontDraftLabel(draft),
        statusNote: _nullIfBlank(draft.statusNote),
        startedAt: draft.startedAt,
        endedAt: draft.endedAt,
        memberIds: List.unmodifiable(draft.memberIds),
      ),
      ..._frontHistory,
    ];
    _frontHistoryController.add(_frontHistory);
    _emitSnapshot(frontHistoryCount: _frontHistory.length);
  }

  @override
  Future<void> updateFrontHistoryEntry(
    String frontId,
    FrontHistoryDraft draft,
  ) async {
    _frontHistory = [
      for (final entry in _frontHistory)
        if (entry.id == frontId)
          FrontHistoryEntry(
            id: entry.id,
            label: _frontDraftLabel(draft),
            statusNote: _nullIfBlank(draft.statusNote),
            startedAt: draft.startedAt,
            endedAt: draft.endedAt,
            memberIds: List.unmodifiable(draft.memberIds),
          )
        else
          entry,
    ];
    _frontHistoryController.add(_frontHistory);
  }

  @override
  Future<void> endCustomFrontSession(String frontId) async {
    final active = _frontHistory.where(
      (entry) =>
          entry.id == frontId && entry.isActive && entry.memberIds.isEmpty,
    );
    if (active.isEmpty) return;
    final label = active.single.label;
    _frontHistory = [
      for (final entry in _frontHistory)
        if (entry.id == frontId)
          FrontHistoryEntry(
            id: entry.id,
            label: entry.label,
            statusNote: entry.statusNote,
            startedAt: entry.startedAt,
            endedAt: DateTime(2026, 1, 1, 13),
            memberIds: entry.memberIds,
          )
        else
          entry,
    ];
    _frontHistoryController.add(_frontHistory);
    _currentCustomFrontLabels = [
      for (final current in _currentCustomFrontLabels)
        if (current != label) current,
    ];
    _emitSnapshot(
      currentFrontLabel: _currentFrontLabel(),
      clearCurrentFront:
          _currentCustomFrontLabels.isEmpty && _currentFrontMemberIds.isEmpty,
    );
  }

  String _frontDraftLabel(FrontHistoryDraft draft) {
    final names = [
      for (final member in _members)
        if (draft.memberIds.contains(member.id)) member.displayName,
    ];
    return names.isEmpty
        ? draft.label?.trim() ?? 'Unknown front'
        : names.join(', ');
  }

  @override
  Future<void> deleteFrontSession(String frontId) async {
    final deletedActive = _frontHistory.any(
      (entry) => entry.id == frontId && entry.isActive,
    );
    _frontHistory = [
      for (final entry in _frontHistory)
        if (entry.id != frontId) entry,
    ];
    _frontHistoryController.add(_frontHistory);
    if (deletedActive) {
      _currentFrontMemberIds = const [];
      _emitCurrentFrontMembers();
    }
    _emitSnapshot(
      frontHistoryCount: _frontHistory.length,
      clearCurrentFront: deletedActive,
    );
  }

  @override
  Future<void> saveGroup(GroupDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return;
    }

    _groups = [
      ..._groups,
      GroupSummary(
        id: 'fake-group-${_groups.length + 1}',
        name: name,
        parentGroupId: _nullIfBlank(draft.parentGroupId),
        colorHex: _nullIfBlank(draft.colorHex),
        description: _nullIfBlank(draft.description),
        emoji: _nullIfBlank(draft.emoji),
      ),
    ];
    _emitGroups();
    _emitSnapshot(groupCount: _groups.length);
  }

  @override
  Future<void> updateGroup(String groupId, GroupDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return;
    }
    _groups = [
      for (final group in _groups)
        if (group.id == groupId)
          GroupSummary(
            id: group.id,
            name: name,
            parentGroupId: _nullIfBlank(draft.parentGroupId),
            colorHex: _nullIfBlank(draft.colorHex),
            description: _nullIfBlank(draft.description),
            emoji: _nullIfBlank(draft.emoji),
          )
        else
          group,
    ];
    _emitGroups();
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    _groups = [
      for (final group in _groups)
        if (group.id != groupId)
          GroupSummary(
            id: group.id,
            name: group.name,
            parentGroupId: group.parentGroupId == groupId
                ? null
                : group.parentGroupId,
            colorHex: group.colorHex,
            description: group.description,
            emoji: group.emoji,
          ),
    ];
    _emitGroups();
    _emitSnapshot(groupCount: _groups.length);
  }

  @override
  Future<void> savePrivacyBucket(PrivacyBucketDraft draft) async {
    final bucket = PrivacyBucketSummary(
      id: 'privacy-bucket-${_privacyBuckets.length + 1}',
      name: draft.name.trim(),
      description: draft.description,
      colorHex: draft.colorHex,
      memberIds: List.unmodifiable(draft.memberIds),
    );
    _privacyBuckets = [..._privacyBuckets, bucket];
    _privacyBucketsController.add(_privacyBuckets);
  }

  @override
  Future<void> updatePrivacyBucket(
    String bucketId,
    PrivacyBucketDraft draft,
  ) async {
    _privacyBuckets = [
      for (final bucket in _privacyBuckets)
        if (bucket.id == bucketId)
          PrivacyBucketSummary(
            id: bucketId,
            name: draft.name.trim(),
            description: draft.description,
            colorHex: draft.colorHex,
            memberIds: List.unmodifiable(draft.memberIds),
          )
        else
          bucket,
    ];
    _privacyBucketsController.add(_privacyBuckets);
  }

  @override
  Future<void> deletePrivacyBucket(String bucketId) async {
    _privacyBuckets = [
      for (final bucket in _privacyBuckets)
        if (bucket.id != bucketId) bucket,
    ];
    _privacyBucketsController.add(_privacyBuckets);
  }

  @override
  Future<void> saveCustomField(CustomFieldDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return;
    }

    _customFields = [
      ..._customFields,
      CustomFieldSummary(
        id: 'fake-custom-field-${_customFields.length + 1}',
        name: name,
        fieldType: draft.fieldType,
        privacy: _nullIfBlank(draft.privacy),
        configuration: draft.configuration,
        position: _customFields.length,
        valueCount: 0,
      ),
    ];
    _customFieldsController.add(_customFields);
  }

  @override
  Future<void> updateCustomField(String fieldId, CustomFieldDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return;
    }

    _customFields = [
      for (final field in _customFields)
        if (field.id == fieldId)
          CustomFieldSummary(
            id: field.id,
            name: name,
            fieldType: draft.fieldType,
            privacy: _nullIfBlank(draft.privacy),
            configuration: draft.configuration,
            position: field.position,
            valueCount: field.valueCount,
          )
        else
          field,
    ];
    _customFieldsController.add(_customFields);
  }

  @override
  Future<CustomFieldTypeMigrationPreview> previewCustomFieldTypeChange(
    String fieldId,
    String requestedType,
  ) async => CustomFieldTypeMigrationPreview(
    fieldId: fieldId,
    fromType: 'text',
    toType: requestedType,
    losslessValueIds: const [],
    unresolvedValueIds: const [],
    values: const [],
  );

  @override
  Future<void> applyCustomFieldTypeChange(
    String fieldId,
    CustomFieldDraft draft, {
    Map<String, Object?> resolutions = const {},
  }) => updateCustomField(fieldId, draft);

  @override
  Future<void> deleteCustomField(String fieldId) async {
    _customFields = [
      for (final field in _customFields)
        if (field.id != fieldId) field,
    ];
    _customFieldValues = [
      for (final value in _customFieldValues)
        if (value.fieldId != fieldId) value,
    ];
    _customFieldsController.add(_customFields);
    _customFieldValuesController.add(_customFieldValues);
  }

  @override
  Future<void> setCustomFieldValue({
    required String fieldId,
    required String? memberId,
    required Object? value,
  }) async {
    final normalized = value is String ? value.trim() : value;
    final ownerId = _nullIfBlank(memberId);
    final existingIndex = _customFieldValues.indexWhere(
      (fieldValue) =>
          fieldValue.fieldId == fieldId && fieldValue.memberId == ownerId,
    );

    if (isEmptyCustomFieldValue(normalized)) {
      if (existingIndex != -1) {
        _customFieldValues = [
          for (var index = 0; index < _customFieldValues.length; index++)
            if (index != existingIndex) _customFieldValues[index],
        ];
      }
    } else if (existingIndex == -1) {
      _customFieldValues = [
        ..._customFieldValues,
        CustomFieldValueSummary(
          id: 'fake-custom-field-value-${_customFieldValues.length + 1}',
          fieldId: fieldId,
          memberId: ownerId,
          value: normalized,
        ),
      ];
    } else {
      _customFieldValues = [
        for (var index = 0; index < _customFieldValues.length; index++)
          if (index == existingIndex)
            CustomFieldValueSummary(
              id: _customFieldValues[index].id,
              fieldId: fieldId,
              memberId: ownerId,
              value: normalized,
            )
          else
            _customFieldValues[index],
      ];
    }

    _customFields = [
      for (final field in _customFields)
        CustomFieldSummary(
          id: field.id,
          name: field.name,
          fieldType: field.fieldType,
          privacy: field.privacy,
          configuration: field.configuration,
          position: field.position,
          valueCount: _customFieldValues
              .where((value) => value.fieldId == field.id)
              .length,
        ),
    ];
    _customFieldsController.add(_customFields);
    _customFieldValuesController.add(_customFieldValues);
  }

  @override
  Future<void> saveNote(NoteDraft draft) async {
    final title = draft.title.trim();
    final body = draft.body.trim();
    if (title.isEmpty && body.isEmpty) {
      return;
    }

    _notes = [
      NoteSummary(
        id: 'fake-note-${_notes.length + 1}',
        title: title.isEmpty ? 'Untitled note' : title,
        body: body,
        memberId: _nullIfBlank(draft.memberId),
        updatedAt: DateTime(2026),
      ),
      ..._notes,
    ];
    _notesController.add(_notes);
    _emitSnapshot(noteCount: _notes.length);
  }

  @override
  Future<void> updateNote(String noteId, NoteDraft draft) async {
    final title = draft.title.trim();
    final body = draft.body.trim();
    if (title.isEmpty && body.isEmpty) {
      return;
    }

    _notes = [
      for (final note in _notes)
        if (note.id == noteId)
          NoteSummary(
            id: note.id,
            title: title.isEmpty ? 'Untitled note' : title,
            body: body,
            memberId: _nullIfBlank(draft.memberId),
            updatedAt: DateTime(2026, 1, 2),
          )
        else
          note,
    ];
    _notesController.add(_notes);
  }

  @override
  Future<void> deleteNote(String noteId) async {
    _notes = [
      for (final note in _notes)
        if (note.id != noteId) note,
    ];
    _notesController.add(_notes);
    _emitSnapshot(noteCount: _notes.length);
  }

  @override
  Future<void> saveMessage(MessageDraft draft) async {
    final body = draft.body.trim();
    if (body.isEmpty) {
      return;
    }

    _messages = [
      MessageSummary(
        id: 'fake-message-${_messages.length + 1}',
        body: body,
        memberId: _nullIfBlank(draft.memberId),
        boardKind: draft.boardKind,
        boardMemberId: draft.boardMemberId,
        parentMessageId: draft.parentMessageId,
        channelId: draft.channelId,
        createdAt: DateTime(2026),
      ),
      ..._messages,
    ];
    _messagesController.add(_messages);
  }

  @override
  Future<void> updateMessage(String messageId, MessageDraft draft) async {
    final body = draft.body.trim();
    if (body.isEmpty) {
      return;
    }

    _messages = [
      for (final message in _messages)
        if (message.id == messageId)
          MessageSummary(
            id: message.id,
            body: body,
            memberId: _nullIfBlank(draft.memberId),
            boardKind: draft.boardKind,
            boardMemberId: draft.boardMemberId,
            parentMessageId: draft.parentMessageId,
            channelId: draft.channelId,
            createdAt: message.createdAt,
            archived: message.archived,
          )
        else
          message,
    ];
    _messagesController.add(_messages);
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    _messages = [
      for (final message in _messages)
        if (message.id != messageId) message,
    ];
    _messagesController.add(_messages);
  }

  @override
  Future<void> restoreMessage(String messageId) async {}

  @override
  Future<void> purgeMessage(String messageId) async {}

  @override
  Future<void> saveChatCategory(ChatCategoryDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) return;
    _chatCategories = [
      ..._chatCategories,
      ChatCategorySummary(
        id: 'fake-chat-category-${_chatCategories.length + 1}',
        name: name,
        description: _nullIfBlank(draft.description),
        position: _chatCategories.length,
      ),
    ];
    _chatCategoriesController.add(_chatCategories);
  }

  @override
  Future<void> updateChatCategory(
    String categoryId,
    ChatCategoryDraft draft,
  ) async {
    _chatCategories = [
      for (final category in _chatCategories)
        if (category.id == categoryId)
          ChatCategorySummary(
            id: category.id,
            name: draft.name.trim(),
            description: _nullIfBlank(draft.description),
            position: category.position,
          )
        else
          category,
    ];
    _chatCategoriesController.add(_chatCategories);
  }

  @override
  Future<void> deleteChatCategory(String categoryId) async {
    _chatCategories = [
      for (final category in _chatCategories)
        if (category.id != categoryId) category,
    ];
    _chatChannels = [
      for (final channel in _chatChannels)
        if (channel.categoryId == categoryId)
          ChatChannelSummary(
            id: channel.id,
            name: channel.name,
            description: channel.description,
            colorHex: channel.colorHex,
            position: channel.position,
          )
        else
          channel,
    ];
    _chatCategoriesController.add(_chatCategories);
    _chatChannelsController.add(_chatChannels);
  }

  @override
  Future<void> saveChatChannel(ChatChannelDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) return;
    _chatChannels = [
      ..._chatChannels,
      ChatChannelSummary(
        id: 'fake-chat-channel-${_chatChannels.length + 1}',
        name: name,
        categoryId: _nullIfBlank(draft.categoryId),
        description: _nullIfBlank(draft.description),
        colorHex: _nullIfBlank(draft.colorHex),
        position: _chatChannels.length,
      ),
    ];
    _chatChannelsController.add(_chatChannels);
  }

  @override
  Future<void> updateChatChannel(
    String channelId,
    ChatChannelDraft draft,
  ) async {
    _chatChannels = [
      for (final channel in _chatChannels)
        if (channel.id == channelId)
          ChatChannelSummary(
            id: channel.id,
            name: draft.name.trim(),
            categoryId: _nullIfBlank(draft.categoryId),
            description: _nullIfBlank(draft.description),
            colorHex: _nullIfBlank(draft.colorHex),
            position: channel.position,
          )
        else
          channel,
    ];
    _chatChannelsController.add(_chatChannels);
  }

  @override
  Future<void> deleteChatChannel(String channelId) async {
    _chatChannels = [
      for (final channel in _chatChannels)
        if (channel.id != channelId) channel,
    ];
    _messages = [
      for (final message in _messages)
        if (message.channelId == channelId)
          MessageSummary(
            id: message.id,
            body: message.body,
            memberId: message.memberId,
            boardKind: 'system',
            boardMemberId: message.boardMemberId,
            parentMessageId: message.parentMessageId,
            createdAt: message.createdAt,
            archived: message.archived,
          )
        else
          message,
    ];
    _chatChannelsController.add(_chatChannels);
    _messagesController.add(_messages);
  }

  @override
  Future<String?> saveReminder(
    ReminderDraft draft, {
    String? reminderId,
  }) async {
    if (failReminderSave) throw StateError('Local write failed');
    await reminderSaveGate?.future;
    final title = draft.title.trim();
    final schedule = draft.scheduleText.trim();
    if (title.isEmpty || schedule.isEmpty) {
      return null;
    }

    final id = reminderId ?? 'fake-reminder-${_reminders.length + 1}';
    _reminders = [
      ReminderSummary(
        id: id,
        title: title,
        body: _nullIfBlank(draft.body),
        scheduleText: schedule,
        scheduleKind: draft.scheduleKind,
        scheduleTime: draft.scheduleTime,
        scheduleDowMask: draft.scheduleDowMask,
        scheduleDom: draft.scheduleDom,
        triggerType: draft.triggerType,
        triggerMemberId: draft.triggerMemberId,
        triggerEvent: draft.triggerEvent,
        delaySeconds: draft.delaySeconds,
        enabled: draft.enabled,
        updatedAt: DateTime(2026),
      ),
      for (final reminder in _reminders)
        if (reminder.id != id) reminder,
    ];
    _remindersController.add(_reminders);
    return id;
  }

  @override
  Future<void> setReminderEnabled(String reminderId, bool enabled) async {
    _reminders = [
      for (final reminder in _reminders)
        if (reminder.id == reminderId)
          ReminderSummary(
            id: reminder.id,
            title: reminder.title,
            body: reminder.body,
            scheduleText: reminder.scheduleText,
            scheduleKind: reminder.scheduleKind,
            scheduleTime: reminder.scheduleTime,
            scheduleDowMask: reminder.scheduleDowMask,
            scheduleDom: reminder.scheduleDom,
            triggerType: reminder.triggerType,
            triggerMemberId: reminder.triggerMemberId,
            triggerEvent: reminder.triggerEvent,
            delaySeconds: reminder.delaySeconds,
            lastFiredAt: reminder.lastFiredAt,
            enabled: enabled,
            updatedAt: DateTime(2026),
          )
        else
          reminder,
    ];
    _remindersController.add(_reminders);
  }

  @override
  Future<void> deleteReminder(String reminderId) async {
    _reminders = [
      for (final reminder in _reminders)
        if (reminder.id != reminderId) reminder,
    ];
    _remindersController.add(_reminders);
  }

  @override
  Future<void> savePoll(PollDraft draft) async {
    final question = draft.question.trim();
    final options = draft.options
        .map((option) => option.trim())
        .where((option) => option.isNotEmpty)
        .toList();
    if (question.isEmpty || options.length < 2) {
      return;
    }

    final pollId = 'fake-poll-${_polls.length + 1}';
    _polls = [
      PollSummary(
        id: pollId,
        question: question,
        description: _nullIfBlank(draft.description),
        kind: draft.kind,
        voteMode: draft.voteMode,
        closed: false,
        updatedAt: DateTime(2026),
        options: [
          for (var index = 0; index < options.length; index++)
            PollOptionSummary(
              id: '$pollId-option-$index',
              body: options[index],
              position: index,
              selected: false,
            ),
        ],
      ),
      ..._polls,
    ];
    _pollsController.add(_polls);
  }

  @override
  Future<void> togglePollOption(
    String pollId,
    String optionId, {
    String? memberId,
  }) async {
    _polls = [
      for (final poll in _polls)
        if (poll.id == pollId && !poll.closed)
          PollSummary(
            id: poll.id,
            question: poll.question,
            description: poll.description,
            kind: poll.kind,
            voteMode: poll.voteMode,
            closed: poll.closed,
            updatedAt: DateTime(2026),
            options: [
              for (final option in poll.options)
                PollOptionSummary(
                  id: option.id,
                  body: option.body,
                  position: option.position,
                  selected: poll.kind == PollKind.singleChoice
                      ? option.id == optionId && !option.selected
                      : option.id == optionId
                      ? !option.selected
                      : option.selected,
                  memberIds:
                      poll.voteMode == PollVoteMode.perMember &&
                          memberId != null
                      ? {
                          for (final id in option.memberIds)
                            if (id != memberId ||
                                (poll.kind == PollKind.multipleChoice &&
                                    option.id != optionId))
                              id,
                          if (option.id == optionId &&
                              !option.memberIds.contains(memberId))
                            memberId,
                        }
                      : option.memberIds,
                ),
            ],
          )
        else
          poll,
    ];
    _pollsController.add(_polls);
  }

  @override
  Future<void> closePoll(String pollId) async {
    _polls = [
      for (final poll in _polls)
        if (poll.id == pollId)
          PollSummary(
            id: poll.id,
            question: poll.question,
            description: poll.description,
            kind: poll.kind,
            voteMode: poll.voteMode,
            closed: true,
            options: poll.options,
            updatedAt: DateTime(2026),
          )
        else
          poll,
    ];
    _pollsController.add(_polls);
  }

  @override
  Future<void> deletePoll(String pollId) async {
    _polls = [
      for (final poll in _polls)
        if (poll.id != pollId) poll,
    ];
    _pollsController.add(_polls);
  }

  @override
  Future<void> recordNotificationEvent(NotificationEventDraft draft) async {
    _notificationEvents = [
      NotificationEventSummary(
        id: 'fake-notification-${_notificationEvents.length + 1}',
        kind: draft.kind,
        title: draft.title,
        body: draft.body,
        createdAt: DateTime(2026),
      ),
      ..._notificationEvents,
    ];
    _notificationEventsController.add(_notificationEvents);
  }

  @override
  Future<void> markNotificationRead(String eventId) async {
    _notificationEvents = [
      for (final event in _notificationEvents)
        NotificationEventSummary(
          id: event.id,
          kind: event.kind,
          title: event.title,
          body: event.body,
          readAt: event.id == eventId ? DateTime(2026) : event.readAt,
          createdAt: event.createdAt,
        ),
    ];
    _notificationEventsController.add(_notificationEvents);
  }

  @override
  Future<void> clearNotificationHistory() async {
    _notificationEvents = const [];
    _notificationEventsController.add(_notificationEvents);
  }

  @override
  Future<List<ReminderSummary>> setCustomFront(String label) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) {
      await clearCurrentFront();
      return const [];
    }
    _currentFrontMemberIds = const [];
    _currentCustomFrontLabels = [trimmed];
    _emitCurrentFrontMembers();
    _emitSnapshot(
      frontHistoryCount: _snapshot.frontHistoryCount + 1,
      currentFrontLabel: _currentFrontLabel(),
    );
    _addFrontHistoryEntry(_snapshot.currentFrontLabel!);
    return const [];
  }

  @override
  Future<List<ReminderSummary>> addCustomFront(String label) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty ||
        _currentCustomFrontLabels.any(
          (current) => current.toLowerCase() == trimmed.toLowerCase(),
        )) {
      return const [];
    }
    _currentCustomFrontLabels = [..._currentCustomFrontLabels, trimmed];
    _emitSnapshot(
      frontHistoryCount: _snapshot.frontHistoryCount + 1,
      currentFrontLabel: _currentFrontLabel(),
    );
    _addFrontHistoryEntry(_snapshot.currentFrontLabel!);
    return const [];
  }

  @override
  Future<void> clearCurrentFront() async {
    _endOpenFrontHistory();
    _currentFrontMemberIds = const [];
    _currentCustomFrontLabels = const [];
    _emitCurrentFrontMembers();
    _emitSnapshot(clearCurrentFront: true);
  }

  @override
  Future<String> buildLocalArchiveJson() async {
    if (_localArchiveJson != null) return _localArchiveJson;
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'pluris_haven.local_archive',
      'version': 1,
      'system': {'id': 'local-system', 'name': _snapshot.systemName},
      'members': [
        for (final member in _members)
          {'id': member.id, 'display_name': member.displayName},
      ],
      'groups': [
        for (final group in _groups) {'id': group.id, 'name': group.name},
      ],
      'notes': [
        for (final note in _notes) {'id': note.id, 'title': note.title},
      ],
      'messages': [
        for (final message in _messages)
          {'id': message.id, 'body': message.body},
      ],
      'reminders': [
        for (final reminder in _reminders)
          {'id': reminder.id, 'title': reminder.title},
      ],
      'polls': [
        for (final poll in _polls)
          {
            'id': poll.id,
            'question': poll.question,
            'kind': poll.kind.storageValue,
          },
      ],
      'poll_options': [
        for (final poll in _polls)
          for (final option in poll.options)
            {
              'id': option.id,
              'poll_id': poll.id,
              'body': option.body,
              'position': option.position,
            },
      ],
      'poll_votes': [],
      'fronts': [
        for (final front in _frontHistory)
          {'id': front.id, 'label': front.label},
      ],
      'front_members': [],
      'notification_events': [
        for (final event in _notificationEvents)
          {'id': event.id, 'title': event.title},
      ],
      'preferences': [],
    });
  }

  @override
  Future<RestoreRehearsalSummary> rehearseLocalArchiveRestore(
    String archiveJson, {
    ImportConflictStrategy strategy = ImportConflictStrategy.prompt,
    String? fileName,
    ImportSource source = ImportSource.plurisHavenArchive,
  }) async {
    lastRehearsedArchiveJson = archiveJson;
    final decoded = jsonDecode(archiveJson);
    final archive = decoded is Map<String, Object?> ? decoded : const {};
    int countList(String key) =>
        archive[key] is List ? (archive[key] as List<Object?>).length : 0;

    return RestoreRehearsalSummary(
      canRestore: true,
      fileName: fileName,
      counts: {
        'members': countList('members'),
        'custom_fronts': 0,
        'groups': countList('groups'),
        'group_members': countList('group_members'),
        'notes': countList('notes'),
        'messages': countList('messages'),
        'reminders': countList('reminders'),
        'custom_fields': countList('custom_fields'),
        'custom_field_values': countList('custom_field_values'),
        'polls': countList('polls'),
        'poll_options': countList('poll_options'),
        'poll_votes': countList('poll_votes'),
        'fronts': countList('fronts'),
        'front_members': countList('front_members'),
        'named_fronts': countList('named_fronts'),
        'named_front_members': countList('named_front_members'),
        'import_records': 1,
        'raw_payloads': countList('raw_payloads'),
        'notification_events': countList('notification_events'),
        'preferences': countList('preferences'),
      },
      checkedAt: DateTime(2026),
      elapsed: const Duration(milliseconds: 17),
    );
  }

  @override
  Future<String> enqueueImportArchiveJob(
    String archiveJson, {
    required ImportConflictStrategy strategy,
    String? fileName,
    required ImportSource source,
  }) async {
    final now = DateTime(2026, 1, 1, 14, _backgroundJobs.length);
    final jobId = 'fake-job-${_backgroundJobs.length + 1}';
    _backgroundJobs = [
      BackgroundJobSummary(
        id: jobId,
        type: 'import_archive',
        status: 'queued',
        source: source.name,
        fileName: fileName,
        createdAt: now,
        updatedAt: now,
      ),
      ..._backgroundJobs,
    ];
    _backgroundJobsController.add(_backgroundJobs);
    return jobId;
  }

  @override
  Future<bool> runBackgroundJob(String jobId) async {
    _backgroundJobs = [
      for (final job in _backgroundJobs)
        job.id == jobId
            ? BackgroundJobSummary(
                id: job.id,
                type: job.type,
                status: 'done',
                source: job.source,
                fileName: job.fileName,
                createdAt: job.createdAt,
                updatedAt: DateTime(2026, 1, 1, 15),
              )
            : job,
    ];
    _backgroundJobsController.add(_backgroundJobs);
    return true;
  }

  @override
  Future<void> importLocalArchiveJson(
    String archiveJson, {
    ImportConflictStrategy strategy = ImportConflictStrategy.skip,
    String? fileName,
    ImportSource source = ImportSource.plurisHavenArchive,
    bool localizeAvatars = true,
  }) async {}

  @override
  Stream<List<Tag>> watchTags() =>
      _tagsController.stream.map((tags) => List.unmodifiable(tags));

  @override
  Future<void> saveTag(Tag tag) async {
    _tags = [
      for (final existing in _tags)
        if (existing.id != tag.id) existing,
      tag,
    ]..sort((left, right) => left.name.compareTo(right.name));
    _tagsController.add(_tags);
  }

  @override
  Future<void> deleteTag(String tagId) async {
    _tags = [
      for (final tag in _tags)
        if (tag.id != tagId) tag,
    ];
    _memberTagIds = {
      for (final entry in _memberTagIds.entries)
        entry.key: [
          for (final id in entry.value)
            if (id != tagId) id,
        ],
    };
    _tagsController.add(_tags);
    _memberTagsController.add(_memberTagIds);
  }

  @override
  Stream<List<Tag>> watchTagsForMember(String memberId) async* {
    List<Tag> assignedTags(Map<String, List<String>> assignments) {
      final ids = assignments[memberId]?.toSet() ?? const <String>{};
      return List.unmodifiable([
        for (final tag in _tags)
          if (ids.contains(tag.id)) tag,
      ]);
    }

    yield assignedTags(_memberTagIds);
    await for (final assignments in _memberTagsController.stream) {
      yield assignedTags(assignments);
    }
  }

  @override
  Future<void> setMemberTags(String memberId, List<String> tagIds) async {
    _memberTagIds = {..._memberTagIds, memberId: tagIds};
    _memberTagsController.add(_memberTagIds);
  }

  @override
  Stream<List<JournalEntry>> watchJournals({String? memberId}) {
    return _journalsController.stream.map((journals) {
      return List.unmodifiable([
        for (final journal in journals)
          if (memberId == null || journal.memberId == memberId) journal,
      ]);
    });
  }

  @override
  Future<void> saveJournal(JournalEntry entry) async {
    _journals = [
      entry,
      for (final journal in _journals)
        if (journal.id != entry.id) journal,
    ]..sort((left, right) => right.createdAt.compareTo(left.createdAt));
    _journalsController.add(_journals);
  }

  @override
  Future<void> deleteJournal(String entryId) async {
    _journals = [
      for (final journal in _journals)
        if (journal.id != entryId) journal,
    ];
    _journalsController.add(_journals);
  }

  @override
  Stream<List<ContentRevision>> watchRevisions(
    String targetType,
    String targetId,
  ) => Stream.value(const []);

  @override
  Future<void> pinRevision(String revisionId) async {}

  @override
  Future<void> unpinRevision(String revisionId) async {}

  @override
  Future<void> restoreRevision(
    String revisionId,
    String targetType,
    String targetId,
  ) async {}

  @override
  Stream<List<FrontAuditEvent>> watchFrontAuditEvents(String frontSessionId) =>
      Stream.value(const []);

  @override
  Stream<List<PollVoteEvent>> watchPollVoteEvents(String pollId) =>
      Stream.value(const []);

  @override
  Stream<List<NamedFront>> watchNamedFronts() =>
      _namedFrontsController.stream.map(List.unmodifiable);

  @override
  Future<void> saveNamedFront(NamedFront front, List<String> memberIds) async {
    _namedFronts = [
      for (final existing in _namedFronts)
        if (existing.id != front.id) existing,
      front,
    ];
    _namedFrontMembers[front.id] = List.unmodifiable(memberIds);
    _namedFrontsController.add(_namedFronts);
  }

  @override
  Future<List<ReminderSummary>> applyNamedFront(String namedFrontId) async {
    NamedFront? front;
    for (final candidate in _namedFronts) {
      if (candidate.id == namedFrontId) {
        front = candidate;
        break;
      }
    }
    if (front == null) {
      return const [];
    }
    final customLabel = front.customLabel?.trim();
    if (customLabel != null && customLabel.isNotEmpty) {
      return setCustomFront(customLabel);
    }
    return setFrontMembers(_namedFrontMembers[namedFrontId] ?? const []);
  }

  @override
  Future<List<ReminderSummary>> addNamedFront(String namedFrontId) async {
    NamedFront? front;
    for (final candidate in _namedFronts) {
      if (candidate.id == namedFrontId) {
        front = candidate;
        break;
      }
    }
    if (front == null) return const [];
    final customLabel = front.customLabel?.trim();
    if (customLabel != null && customLabel.isNotEmpty) {
      return addCustomFront(customLabel);
    }
    return addFrontMembers(_namedFrontMembers[namedFrontId] ?? const []);
  }

  @override
  Future<void> deleteNamedFront(String namedFrontId) async {
    _namedFronts = [
      for (final front in _namedFronts)
        if (front.id != namedFrontId) front,
    ];
    _namedFrontMembers.remove(namedFrontId);
    _namedFrontsController.add(_namedFronts);
  }

  @override
  Stream<List<PendingAction>> watchPendingActions() => Stream.value(const []);

  @override
  Future<void> cancelPendingAction(String actionId) async {}

  @override
  Future<void> finalizePendingActions() async {}

  @override
  Future<void> reorderMember(
    String memberId,
    String? prevRank,
    String? nextRank,
  ) async {}

  List<MemberSummary> get _visibleMembers => _members
      .where((member) => !member.archived && !member.isCustomFront)
      .toList(growable: false);

  void _emitMembers() {
    _membersController.add(_members);
    _emitCurrentFrontMembers();
  }

  void _emitGroups() {
    _groupsController.add(_groupsWithCounts());
  }

  Set<String> _normalizedFakeGroupIds(MemberDraft draft) {
    final ids = <String>{};
    for (final groupId in draft.groupIds ?? const <String>[]) {
      final normalized = _nullIfBlank(groupId);
      if (normalized != null) {
        ids.add(normalized);
      }
    }
    final folderId = _nullIfBlank(draft.folderId);
    if (folderId != null) {
      ids.add(folderId);
    }
    return ids;
  }

  String? _firstFakeGroupId(Set<String> groupIds) {
    return groupIds.isEmpty ? null : groupIds.first;
  }

  List<GroupSummary> _groupsWithCounts() {
    final counts = <String, int>{};
    for (final member in _members) {
      final ids = <String>{...member.groupIds};
      if (ids.isEmpty && member.folderId != null) {
        ids.add(member.folderId!);
      }
      for (final groupId in ids) {
        counts[groupId] = (counts[groupId] ?? 0) + 1;
      }
    }
    return [
      for (final group in _groups)
        GroupSummary(
          id: group.id,
          name: group.name,
          parentGroupId: group.parentGroupId,
          colorHex: group.colorHex,
          description: group.description,
          emoji: group.emoji,
          memberCount: counts[group.id] ?? 0,
        ),
    ];
  }

  List<MemberSummary> _currentFrontMembers() {
    final ids = _currentFrontMemberIds.toSet();
    return [
      for (final member in _visibleMembers)
        if (ids.contains(member.id)) member,
    ];
  }

  void _emitCurrentFrontMembers() {
    _currentFrontMembersController.add(_currentFrontMembers());
  }

  String _currentFrontLabel() => [
    ..._currentCustomFrontLabels,
    for (final member in _currentFrontMembers()) member.displayName,
  ].join(', ');

  void _addFrontHistoryEntry(String label) {
    final now = DateTime(2026, 1, 1, 12, _frontHistory.length);
    _endOpenFrontHistory(endedAt: now);
    _frontHistory = [
      FrontHistoryEntry(
        id: 'fake-front-${_frontHistory.length + 1}',
        label: label,
        startedAt: now,
        memberIds: List.unmodifiable(_currentFrontMemberIds),
      ),
      ..._frontHistory,
    ];
    _frontHistoryController.add(_frontHistory);
  }

  void _endOpenFrontHistory({DateTime? endedAt}) {
    final ended = endedAt ?? DateTime(2026, 1, 1, 13);
    _frontHistory = [
      for (final entry in _frontHistory)
        entry.isActive
            ? FrontHistoryEntry(
                id: entry.id,
                label: entry.label,
                statusNote: entry.statusNote,
                startedAt: entry.startedAt,
                endedAt: ended,
                memberIds: entry.memberIds,
              )
            : entry,
    ];
    _frontHistoryController.add(_frontHistory);
  }

  void _emitSnapshot({
    int? memberCount,
    int? groupCount,
    int? noteCount,
    int? frontHistoryCount,
    String? currentFrontLabel,
    bool clearCurrentFront = false,
  }) {
    _snapshot = HomeSnapshot(
      systemName: _snapshot.systemName,
      memberCount: memberCount ?? _snapshot.memberCount,
      groupCount: groupCount ?? _snapshot.groupCount,
      noteCount: noteCount ?? _snapshot.noteCount,
      frontHistoryCount: frontHistoryCount ?? _snapshot.frontHistoryCount,
      currentFrontLabel: clearCurrentFront
          ? null
          : currentFrontLabel ?? _snapshot.currentFrontLabel,
    );
    _controller.add(_snapshot);
  }

  String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Future<void> close() async {
    await _controller.close();
    await _customizationController.close();
    await _membersController.close();
    await _currentFrontMembersController.close();
    await _groupsController.close();
    await _privacyBucketsController.close();
    await _notesController.close();
    await _messagesController.close();
    await _remindersController.close();
    await _customFieldsController.close();
    await _customFieldValuesController.close();
    await _pollsController.close();
    await _notificationEventsController.close();
    await _frontHistoryController.close();
    await _backgroundJobsController.close();
    await _namedFrontsController.close();
    await _tagsController.close();
    await _memberTagsController.close();
    await _journalsController.close();
  }
}
