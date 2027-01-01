enum ImportInputKind {
  file('File'),
  liveToken('Live token'),
  encryptedFile('Encrypted file');

  const ImportInputKind(this.label);

  final String label;
}

enum ImporterStatus {
  planned('planned'),
  next('next'),
  ready('ready');

  const ImporterStatus(this.label);

  final String label;
}

enum ImportConflictStrategy {
  prompt('prompt', 'Ask how to handle matches'),
  create('create', 'Create new records'),
  skip('skip', 'Skip existing matches'),
  update('update', 'Update existing matches');

  const ImportConflictStrategy(this.storageValue, this.label);

  final String storageValue;
  final String label;
}

enum ImportSource {
  plurisHavenArchive(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['local IDs', 'PluralKit IDs', 'normalized names'],
  ),
  simplyPlural(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['Simply Plural IDs', 'PluralKit IDs', 'normalized names'],
  ),
  pluralKitFile(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['PluralKit UUIDs', 'PluralKit short IDs', 'normalized names'],
  ),
  pluralKitLive(
    inputKinds: [ImportInputKind.liveToken],
    status: ImporterStatus.ready,
    dedupeKeys: ['PluralKit UUIDs', 'PluralKit short IDs'],
  ),
  tupperbox(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['Tupperbox IDs', 'normalized names'],
  ),
  pluralSpace(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['PluralSpace IDs', 'normalized names'],
  ),
  openPlural(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: [
      'OpenPlural IDs',
      'source IDs',
      'PluralKit IDs',
      'normalized names',
    ],
  ),
  pluralPort(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['PluralPort IDs', 'source IDs', 'normalized names'],
  ),
  prism(
    inputKinds: [ImportInputKind.encryptedFile],
    status: ImporterStatus.planned,
    dedupeKeys: ['Prism IDs', 'normalized names'],
  ),
  ampersand(
    inputKinds: [ImportInputKind.file],
    status: ImporterStatus.ready,
    dedupeKeys: ['Ampersand UUIDs', 'normalized names'],
  );

  const ImportSource({
    required this.inputKinds,
    required this.status,
    required this.dedupeKeys,
  });

  final List<ImportInputKind> inputKinds;
  final ImporterStatus status;
  final List<String> dedupeKeys;

  bool get requiresRawPayloadRetention => this == ImportSource.pluralPort;

  String get jobSource => switch (this) {
    ImportSource.plurisHavenArchive => 'plurishaven_archive',
    ImportSource.simplyPlural => 'simplyplural_file',
    ImportSource.pluralKitFile => 'pluralkit_file',
    ImportSource.pluralKitLive => 'pluralkit_api',
    ImportSource.tupperbox => 'tupperbox_file',
    ImportSource.pluralSpace => 'pluralspace_file',
    ImportSource.openPlural => 'openplural_file',
    ImportSource.pluralPort => 'pluralport_file',
    ImportSource.prism => 'prism_file',
    ImportSource.ampersand => 'ampersand_file',
  };

  String get inputLabel => inputKinds.map((kind) => kind.label).join(' + ');

  String get dedupeLabel => dedupeKeys.join(', ');
}

class PluralKitLiveImportShape {
  const PluralKitLiveImportShape();

  String get authHeaderName => 'Authorization';

  String get systemEndpoint => '/systems/@me';

  String get membersEndpoint => '/systems/@me/members';

  String get groupsEndpoint => '/systems/@me/groups?with_members=true';

  String get switchesEndpoint => '/systems/@me/switches?limit=100';

  Duration get pageDelay => const Duration(milliseconds: 600);

  List<String> get firstImportSteps => const [
    'Validate token with GET /systems/@me',
    'Fetch members from GET /systems/@me/members',
    'Fetch groups from GET /systems/@me/groups?with_members=true',
    'Page switches from GET /systems/@me/switches?limit=100',
    'Convert switches to local front intervals',
    'Stage dedupe review before writing records',
  ];
}
