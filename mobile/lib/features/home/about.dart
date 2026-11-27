part of 'home_page.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final darkLogo = Theme.of(context).brightness == Brightness.dark;
    return SpPage(
      children: [
        SpCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(
                darkLogo
                    ? 'assets/brand/pluris_haven_alternate_dark.png'
                    : 'assets/brand/pluris_haven_icon.png',
                key: const ValueKey('about-brand-logo'),
                width: darkLogo ? 120 : 96,
                height: darkLogo ? 160 : 96,
                cacheWidth: 240,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.appName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.appTagline,
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.madeBySystemsStatement,
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SpSettingsGroup(
          title: l10n.aboutGroupTitle,
          rows: [
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) => SpSettingsRow(
                l10n.appVersionLabel,
                snapshot.hasData
                    ? l10n.appVersionValue(
                        snapshot.data!.version,
                        snapshot.data!.buildNumber,
                      )
                    : l10n.unknownLabel,
                trailing: const SizedBox.shrink(),
                interactive: false,
              ),
            ),
            SpSettingsRow(l10n.storageLabel, l10n.storageValue),
            SpSettingsRow(
              l10n.compatibilityLabel,
              l10n.importCompatibilityValue,
              trailing: const SizedBox.shrink(),
              interactive: false,
            ),
            SpSettingsRow(
              l10n.madeByLabel,
              l10n.madeByValue,
              trailing: const SizedBox.shrink(),
              interactive: false,
            ),
            SpSettingsRow(
              l10n.openSourceLicencesLabel,
              l10n.openSourceLicencesValue,
              onTap: () => showLicensePage(
                context: context,
                applicationName: l10n.appName,
                applicationLegalese: '© 2026 EndofTimeWorks LLC',
              ),
            ),
            SpSettingsRow(
              l10n.sourceLabel,
              'github.com/EndofTimeWorks/pluris-haven',
              onTap: () => launchExternalUrl(
                context,
                Uri.https('github.com', '/EndofTimeWorks/pluris-haven'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SpSettingsGroup(
          title: l10n.optionalSupportTitle,
          rows: [
            SpSettingsRow(
              l10n.githubSponsorsTitle,
              'EndofTimeWorks',
              onTap: () => launchExternalUrl(
                context,
                Uri.https('github.com', '/sponsors/EndofTimeWorks'),
              ),
            ),
            SpSettingsRow(
              l10n.patreonTitle,
              'patreon.com/EndofTimeWorks',
              onTap: () => launchExternalUrl(
                context,
                Uri.https('patreon.com', '/EndofTimeWorks'),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        SpCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.moneroTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('copy-monero-address-button'),
                    tooltip: l10n.copyMoneroTooltip,
                    onPressed: () => _copyMoneroAddress(context),
                    icon: const Icon(Icons.copy_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SelectableText(
                _moneroAddress,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

const _moneroAddress =
    '85xURN4NDUbULxsVcVMA8EQSLDonAYvuc945g1sQckZvXXeTXg9dLnB7tHmNqKEUFzGEkquDqCTuHS1Ca9yPCjXcNXrTvvZ';

void _copyMoneroAddress(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  Clipboard.setData(const ClipboardData(text: _moneroAddress));
  messenger.showSnackBar(SnackBar(content: Text(l10n.moneroAddressCopied)));
}

Future<void> launchExternalUrl(BuildContext context, Uri url) async {
  final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.couldNotOpenUrl(url.toString()))),
    );
  }
}

Future<void> confirmDelete(
  BuildContext context, {
  required String title,
  required String body,
  required Future<void> Function() onDelete,
  String? confirmLabel,
  String Function(Object error)? failureMessage,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final invokingFocus = FocusManager.instance.primaryFocus;
  final focusScope = FocusScope.of(context);
  final nearbyFocus = focusScope.traversalDescendants.toList();
  final invokingIndex = invokingFocus == null
      ? -1
      : nearbyFocus.indexOf(invokingFocus);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel ?? l10n.deleteButtonLabel),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    try {
      await onDelete();
    } on Object catch (error) {
      appDebugLog('Could not remove item', error: error);
      messenger.showSnackBar(
        SnackBar(
          content: Text(failureMessage?.call(error) ?? l10n.actionFailedPlain),
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (invokingFocus?.context != null &&
          invokingFocus!.canRequestFocus &&
          focusScope.traversalDescendants.contains(invokingFocus)) {
        invokingFocus.requestFocus();
      } else {
        final candidates = [
          ...nearbyFocus.skip(invokingIndex < 0 ? 0 : invokingIndex + 1),
          ...nearbyFocus
              .take(invokingIndex < 0 ? 0 : invokingIndex)
              .toList()
              .reversed,
        ];
        for (final node in candidates) {
          if (node.context != null && node.canRequestFocus) {
            node.requestFocus();
            return;
          }
        }
        focusScope.nextFocus();
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }
}
