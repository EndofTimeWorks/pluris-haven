// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get customizeTitle => 'Customise';

  @override
  String get themeRowTitle => 'Theme';

  @override
  String get visualThemeRowTitle => 'Visual style';

  @override
  String get navigationLayoutRowTitle => 'Navigation layout';

  @override
  String get fontFamilyRowTitle => 'Font';

  @override
  String get accentColorLabel => 'Accent colour';

  @override
  String get openColorPickerTooltip => 'Open colour picker';

  @override
  String get pickCustomColorButton => 'Pick a custom colour';

  @override
  String get selectColorDialogTitle => 'Select colour';

  @override
  String get applyColorButton => 'Use colour';

  @override
  String get compactDashboardTitle => 'Compact dashboard';

  @override
  String get compactDashboardSubtitle => 'smaller shortcuts, more room';

  @override
  String get dashboardSubtitlesTitle => 'Dashboard subtitles';

  @override
  String get dashboardSubtitlesSubtitle => 'show counts under shortcuts';

  @override
  String get languageRowTitle => 'Language';

  @override
  String get accessibilityGroupTitle => 'Accessibility';

  @override
  String get reducedMotionTitle => 'Reduced motion';

  @override
  String get reducedMotionSubtitle => 'request simpler, slower-moving UI';

  @override
  String get frontingNotificationTitle => 'Fronting notification';

  @override
  String get frontingNotificationSubtitle =>
      'keep the current front visible in Android status';

  @override
  String get frontStatusShowOnLockScreenTitle => 'Show on lock screen';

  @override
  String get frontStatusShowOnLockScreenSubtitle =>
      'reveal this notification before the device is unlocked';

  @override
  String get frontStatusRevealMemberNameTitle => 'Show fronting member\'s name';

  @override
  String get frontStatusRevealMemberNameSubtitle =>
      'otherwise the notification only says Pluris Haven is active';

  @override
  String get appLockTitle => 'App lock';

  @override
  String get appLockSubtitle =>
      'require your device screen lock or biometrics to open the app';

  @override
  String get screenshotBlockingTitle => 'Block screenshots';

  @override
  String get screenshotBlockingSubtitle =>
      'hide app content from screenshots and screen recordings';

  @override
  String get iosPrivacyScreenTitle => 'Privacy screen';

  @override
  String get iosPrivacyScreenSubtitle =>
      'hide app content in the app switcher and during screen recording';

  @override
  String get appLockReason => 'Unlock Pluris Haven';

  @override
  String get appLockedTitle => 'Pluris Haven is locked';

  @override
  String get appLockedBody => 'Unlock your device to continue.';

  @override
  String get appLockLoadingBody => 'Loading private settings…';

  @override
  String get appLockCredentialsRestoreBody =>
      'Device authentication is unavailable. Restore your device PIN, passcode, or biometrics to unlock Pluris Haven.';

  @override
  String get appLockUnlockButton => 'Unlock';

  @override
  String get localMigrationFailureTitle => 'Local data needs recovery';

  @override
  String get localMigrationFailureBody =>
      'Pluris Haven could not finish preparing local data. Your data has not been replaced. Keep this device available and restore or export from a device that can still open the archive.';

  @override
  String get dataLoadFailedTitle => 'Could not load your data';

  @override
  String get dataLoadFailedBody =>
      'Your saved data has not been removed. Try again, or restart the app if the problem continues.';

  @override
  String get actionFailedPlain => 'Could not complete that action. Try again.';

  @override
  String get profileSaveFailedPlain =>
      'Could not save the system profile. Check the fields and try again.';

  @override
  String get importFailedPlain =>
      'Import failed. Check the file and try again.';

  @override
  String get archiveBuildFailedPlain =>
      'Could not build the archive. Your local data remains saved.';

  @override
  String get fileSaveFailedPlain =>
      'Could not save the file on this device. Try again or choose another export option.';

  @override
  String get clipboardCopyFailedPlain =>
      'Could not copy the archive. Try again or save it as a file.';

  @override
  String get archiveAuthenticationFailedReason =>
      'Check the recovery code or password and whether the file is complete.';

  @override
  String get encryptedBackupRestoreFailedPlain =>
      'Could not restore this encrypted backup. Check its recovery details and try again.';

  @override
  String get retryButton => 'Try again';

  @override
  String get plurisHavenAppName => 'Pluris Haven';

  @override
  String get privateReminderNotificationTitle => 'Pluris Haven reminder';

  @override
  String get privateNotificationBody => 'Open Pluris Haven to view.';

  @override
  String get currentlyFrontingNotificationTitle => 'Currently fronting';

  @override
  String get remindersChannelName => 'Reminders';

  @override
  String get remindersChannelDescription =>
      'Front check-ins and custom reminders';

  @override
  String get frontStatusChannelName => 'Front status';

  @override
  String get frontStatusChannelDescription =>
      'Persistent currently-fronting status';

  @override
  String get notificationsUnavailableTitle => 'Notifications unavailable';

  @override
  String get notificationsUnavailableBody =>
      'Pluris Haven could not start this device\'s notification service. Reminders stay saved, but they may not appear outside the app until it restarts successfully.';

  @override
  String get notificationsPermissionDeniedBody =>
      'Notification permission was not granted. Your reminders stay saved.';

  @override
  String get highContrastTitle => 'High contrast';

  @override
  String get highContrastSubtitle => 'stronger text and clearer borders';

  @override
  String get largerAppTextTitle => 'Larger app text';

  @override
  String get largerAppTextSubtitle => 'increase Pluris Haven text sizing';

  @override
  String get compactListsTitle => 'Compact lists';

  @override
  String get compactListsSubtitle => 'denser controls and repeated rows';

  @override
  String get localDefaultsTitle => 'Local defaults';

  @override
  String get securityRowTitle => 'Security';

  @override
  String get securityRowValue => 'device storage';

  @override
  String get syncRowTitle => 'Sync';

  @override
  String get syncRowValue => 'unavailable';

  @override
  String get currentColorLabel => 'Current colour';

  @override
  String get copyHexColorTooltip => 'Copy hex colour';

  @override
  String get customHexFieldLabel => 'Custom hex';

  @override
  String get useCustomColorLabel => 'Use custom colour';

  @override
  String usePresetLabel(String presetLabel) {
    return 'Use $presetLabel preset';
  }

  @override
  String customAccentChipLabel(String hex) {
    return 'Custom $hex';
  }

  @override
  String get hexDigitsErrorText => 'Use 6 hex digits, like #7B61FF.';

  @override
  String get chooseLanguageTitle => 'Choose your language';

  @override
  String get chooseLanguageSubtitle =>
      'Interface text stays English until translations are added.';

  @override
  String get dashboardShortcutsTitle => 'Dashboard shortcuts';

  @override
  String get bottomNavigationShortcutsTitle => 'Bottom navigation shortcuts';

  @override
  String get bottomNavigationShortcutsBody =>
      'Choose up to three tabs. You can still open everything from the menu.';

  @override
  String get navigationShortcutShownLabel => 'shown in bottom navigation';

  @override
  String get navigationShortcutHiddenLabel => 'available in drawer';

  @override
  String navigationShortcutSemanticLabel(String shortcutTitle) {
    return 'Bottom navigation shortcut $shortcutTitle';
  }

  @override
  String get resetNavigationTitle => 'Restore default bottom shortcuts';

  @override
  String get resetNavigationValue => 'replace these shortcuts and their order';

  @override
  String get shortcutShownLabel => 'shown on dashboard';

  @override
  String get shortcutHiddenLabel => 'hidden';

  @override
  String get moveUpTooltip => 'Move up';

  @override
  String get moveDownTooltip => 'Move down';

  @override
  String get resetDashboardTitle => 'Restore default dashboard shortcuts';

  @override
  String get resetDashboardValue => 'replace these shortcuts and their order';

  @override
  String get syncOffTitle => 'Device sync is not available';

  @override
  String get localStatusPill => 'local';

  @override
  String get syncOffDescription =>
      'Device synchronisation isn\'t available. Your data stays here. Use Import / Export to save an encrypted .phx.json archive.';

  @override
  String get encryptedSyncLabel => 'Encrypted sync';

  @override
  String get encryptedSyncValue => 'unavailable';

  @override
  String get friendsLabel => 'Friends';

  @override
  String get friendsValue => 'not shared';

  @override
  String get backupsLabel => 'Backups';

  @override
  String get backupsValue => 'encrypted .phx.json files in Import / Export';

  @override
  String get notificationHistoryTitle => 'Notification history';

  @override
  String get clearNotificationHistoryButton => 'Clear history';

  @override
  String get clearNotificationHistoryTitle => 'Clear notification history?';

  @override
  String get clearNotificationHistoryBody =>
      'This removes notification history stored on this device and from future exports. Existing archives and other copies are unchanged.';

  @override
  String get noNotificationsYetTitle => 'No notifications yet';

  @override
  String get noNotificationsYetBody =>
      'Front notifications and reminders will be recorded here.';

  @override
  String get newStatusPill => 'new';

  @override
  String markNotificationReadButton(String title) {
    return 'Mark $title as read';
  }

  @override
  String get appTagline =>
      'Offline-first system, identity, and journaling tools.';

  @override
  String get madeBySystemsStatement =>
      'Made by systems. Welcoming systems, collectives, individuals, and anyone who finds these tools useful.';

  @override
  String get aboutGroupTitle => 'About';

  @override
  String get appVersionLabel => 'App version';

  @override
  String appVersionValue(String version, String buildNumber) {
    return '$version (build $buildNumber)';
  }

  @override
  String get storageLabel => 'Storage';

  @override
  String get storageValue => 'saved on device';

  @override
  String get compatibilityLabel => 'Compatibility';

  @override
  String get sourceLabel => 'Source';

  @override
  String get madeByLabel => 'Made by';

  @override
  String get madeByValue => 'Pluris Haven by EndofTimeWorks';

  @override
  String get openSourceLicencesLabel => 'Open-source licences';

  @override
  String get openSourceLicencesValue => 'libraries this app uses';

  @override
  String get optionalSupportTitle => 'Optional support';

  @override
  String get copyMoneroTooltip => 'Copy Monero address';

  @override
  String get moneroAddressCopied => 'Monero address copied';

  @override
  String couldNotOpenUrl(String url) {
    return 'Could not open $url';
  }

  @override
  String get cancelButtonLabel => 'Cancel';

  @override
  String get deleteButtonLabel => 'Delete';

  @override
  String get dashboardMainSectionTitle => 'Main';

  @override
  String get noDashboardShortcutsTitle => 'No dashboard shortcuts';

  @override
  String get firstRunTitle => 'Start here';

  @override
  String get firstRunBody =>
      'Add a member to start, or import a file if you already have one.';

  @override
  String get firstRunImportAction => 'Import a file';

  @override
  String get noDashboardShortcutsBody =>
      'Open App options to add shortcuts back.';

  @override
  String dashboardShortcutSemanticLabel(String title) {
    return '$title dashboard shortcut';
  }

  @override
  String get dashboardShortcutMembersTitle => 'Members';

  @override
  String get dashboardShortcutFrontHistoryTitle => 'Front History';

  @override
  String get dashboardShortcutCustomFrontsTitle => 'Custom fronts';

  @override
  String get dashboardShortcutCustomFrontsSubtitle => 'saved states';

  @override
  String get dashboardShortcutGroupsTitle => 'Groups';

  @override
  String get dashboardShortcutNotesTitle => 'Notes';

  @override
  String get dashboardShortcutJournalsTitle => 'Journals';

  @override
  String get dashboardShortcutJournalsSubtitle => 'long entries';

  @override
  String get dashboardShortcutImportExportTitle => 'Import / Export';

  @override
  String get dashboardShortcutImportExportSubtitle => 'local archive';

  @override
  String get dashboardShortcutSyncSubtitle => 'availability and backups';

  @override
  String get dashboardShortcutCustomizeSubtitle => 'layout and theme';

  @override
  String get dashboardShortcutAnalyticsTitle => 'Analytics';

  @override
  String get dashboardShortcutAnalyticsSubtitle => 'local stats';

  @override
  String get dashboardShortcutRemindersTitle => 'Reminders';

  @override
  String get dashboardShortcutRemindersSubtitle => 'schedules and alerts';

  @override
  String get dashboardShortcutCustomFieldsTitle => 'Custom Fields';

  @override
  String get dashboardShortcutCustomFieldsSubtitle => 'profile fields';

  @override
  String get dashboardShortcutFriendsSubtitle => 'sync required';

  @override
  String get dashboardShortcutChatTitle => 'Chat';

  @override
  String get dashboardShortcutChatSubtitle => 'offline board';

  @override
  String get dashboardShortcutPollsTitle => 'Polls';

  @override
  String get dashboardShortcutPollsSubtitle => 'questions and votes';

  @override
  String get dashboardShortcutUsefulLinksTitle => 'Useful Links';

  @override
  String get dashboardShortcutUsefulLinksSubtitle => 'help and links';

  @override
  String get dashboardShortcutPrivacyBucketsTitle => 'Privacy Buckets';

  @override
  String get dashboardShortcutPrivacyBucketsSubtitle => 'local visibility';

  @override
  String get dashboardShortcutTokensTitle => 'Tokens';

  @override
  String get dashboardShortcutTokensSubtitle => 'sync later';

  @override
  String get dashboardShortcutUserReportTitle => 'User Report';

  @override
  String get dashboardShortcutUserReportSubtitle => 'diagnostics';

  @override
  String get dashboardShortcutNotificationHistoryTitle =>
      'Notification History';

  @override
  String get dashboardShortcutNotificationHistorySubtitle => 'local log';

  @override
  String get dashboardShortcutHowtosTitle => 'How-tos';

  @override
  String get dashboardShortcutHowtosSubtitle => 'offline guides';

  @override
  String get dashboardShortcutAccountSettingsTitle => 'Account Settings';

  @override
  String get dashboardShortcutAccountSettingsSubtitle => 'local profile';

  @override
  String frontHistoryCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String groupCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groups',
      one: '1 group',
    );
    return '$_temp0';
  }

  @override
  String noteCountSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get serverAccountsUnavailable =>
      'Server accounts are unavailable in this app session.';

  @override
  String get optionalServerAccountTitle => 'Optional server account';

  @override
  String get serverConnectDescription =>
      'Connect an HTTPS server to use encrypted online backups and account features. Local use stays independent.';

  @override
  String get serverUrlLabel => 'Server URL';

  @override
  String get connectServerButton => 'Check and connect';

  @override
  String get connectedServerFallback => 'Connected server';

  @override
  String get signInButton => 'Sign in';

  @override
  String get forgotPasswordButton => 'Forgot password?';

  @override
  String get useResetTokenButton => 'I have a reset token';

  @override
  String get resetPasswordTitle => 'Reset server password';

  @override
  String get resetTokenLabel => 'Reset token';

  @override
  String get resetPasswordButton => 'Reset password';

  @override
  String get createAccountButton => 'Create account';

  @override
  String get disconnectButton => 'Disconnect';

  @override
  String get accountFallback => 'Account';

  @override
  String get thisDeviceLabel => 'This device';

  @override
  String get activeServerSessionLabel => 'Active server session';

  @override
  String get revokeSessionTooltip => 'Revoke session';

  @override
  String get securityHistoryTitle => 'Security history';

  @override
  String get securityHistoryDescription =>
      'Recent security-sensitive account actions. This history never includes IP addresses, email addresses, device names, tokens, backup names, or archive content.';

  @override
  String get securityHistoryEmpty => 'No security actions recorded yet.';

  @override
  String get securityEventSignedOut => 'A device signed out';

  @override
  String get securityEventPasswordChanged => 'Password changed';

  @override
  String get securityEventSessionRevoked => 'A device session was revoked';

  @override
  String get securityEventBackupRecoveryStarted =>
      'Encrypted backup recovery started';

  @override
  String get securityEventBackupDeleted => 'Encrypted backup deleted';

  @override
  String get securityEventAccountDeleted => 'Server account deleted';

  @override
  String get securityEventAccountDeletionRequested =>
      'Server account deletion scheduled';

  @override
  String get securityEventAccountRecovered => 'Server account recovered';

  @override
  String get securityEventUnknown => 'Security action recorded';

  @override
  String get refreshButton => 'Refresh';

  @override
  String get signOutButton => 'Sign out';

  @override
  String get deleteServerAccountButton => 'Delete server account';

  @override
  String get deleteServerAccountTitle => 'Delete server account?';

  @override
  String get deleteServerAccountBody =>
      'This signs you out and schedules server data for deletion in 30 days. To recover the account during that time, reset its password, then sign in. Local app data stays on this device.';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get changePasswordButton => 'Change password';

  @override
  String get changePasswordTitle => 'Change server password';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get confirmNewPasswordLabel => 'Confirm new password';

  @override
  String get passwordsDoNotMatchError => 'Passwords do not match.';

  @override
  String get passwordChangedMessage =>
      'Password changed. Other device sessions were signed out.';

  @override
  String get deleteAccountButton => 'Delete account';

  @override
  String get createServerAccountTitle => 'Create server account';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get emailLabel => 'Email';

  @override
  String get invalidEmailError => 'Enter a valid email address.';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordLengthError => 'Use at least 12 characters.';

  @override
  String get deviceNameLabel => 'Device name';

  @override
  String get requiredFieldError => 'This field is required.';

  @override
  String get onlineBackupUnavailable =>
      'Online backup is unavailable in this app session.';

  @override
  String get encryptedOnlineBackupTitle => 'Encrypted online backup';

  @override
  String get backupEncryptionDescription =>
      'Snapshots need this device\'s key to restore. For recovery if the key is lost or on another device, export a password-protected .phx.json archive.';

  @override
  String get backupSignInDescription =>
      'Connect and sign in from Account Settings first.';

  @override
  String get backupUploadProgressLabel => 'Encrypted backup upload progress';

  @override
  String backupUploadProgressValue(int completed, int total) {
    return '$completed of $total chunks';
  }

  @override
  String get createUploadSnapshotButton => 'Create and upload snapshot';

  @override
  String backupSnapshotProgress(
    int uploadedChunks,
    int chunkCount,
    int uploadedBytes,
    int totalBytes,
  ) {
    return '$uploadedChunks/$chunkCount chunks, $uploadedBytes/$totalBytes bytes';
  }

  @override
  String get restoreEncryptedBackupButton => 'Restore this backup';

  @override
  String get restoreEncryptedBackupTitle => 'Restore encrypted backup?';

  @override
  String get restoreEncryptedBackupBody =>
      'This backup needs the key from the device that created it. Restoring merges it into local data and updates matching records. Keep a password-protected .phx.json archive before continuing.';

  @override
  String get restoreEncryptedBackupConfirm => 'Restore backup';

  @override
  String get restoringEncryptedBackup =>
      'Downloading and restoring encrypted backup...';

  @override
  String get encryptedBackupRestored => 'Encrypted backup restored.';

  @override
  String encryptedBackupRestoreFailed(String error) {
    return 'Could not restore encrypted backup: $error';
  }

  @override
  String get deleteEncryptedBackupTooltip => 'Delete encrypted backup';

  @override
  String get deleteEncryptedBackupTitle => 'Delete encrypted backup?';

  @override
  String get deleteEncryptedBackupBody =>
      'This server copy will be permanently removed.';

  @override
  String get friendsSignInBody =>
      'Connect and sign in to a server from Account Settings first.';

  @override
  String get localDataLabel => 'Local data';

  @override
  String get notSharedValue => 'not shared';

  @override
  String get requestsLabel => 'Requests';

  @override
  String get offValue => 'off';

  @override
  String get friendsDisabledBody =>
      'This server has friend connections disabled.';

  @override
  String get serverDisabledValue => 'server disabled';

  @override
  String get friendCodeTitle => 'Friend code';

  @override
  String get rotateFriendCodePrompt => 'Rotate to create a new code';

  @override
  String get rotateFriendCodeButton => 'Rotate friend code';

  @override
  String get someoneElsesCodeLabel => 'Someone else’s code';

  @override
  String get sendRequestButton => 'Send request';

  @override
  String get pendingRequestsTitle => 'Pending requests';

  @override
  String get noPendingRequests => 'No pending requests.';

  @override
  String get acceptRequestTooltip => 'Accept request';

  @override
  String get declineRequestTooltip => 'Decline request';

  @override
  String get cancelRequestTooltip => 'Cancel request';

  @override
  String get noFriendsYet => 'No friends yet.';

  @override
  String get nothingShared => 'Nothing shared';

  @override
  String permissionsShared(int count) {
    return '$count permissions shared';
  }

  @override
  String get removeFriendTitle => 'Remove friend?';

  @override
  String get removeFriendBody =>
      'The friendship and its sharing permissions will be removed.';

  @override
  String blockUserTitle(String displayName) {
    return 'Block $displayName?';
  }

  @override
  String get blockUserBody =>
      'This removes the friendship, pending requests, and every sharing permission in both directions.';

  @override
  String get sharingPermissionsLabel => 'Sharing permissions';

  @override
  String get removeFriendButton => 'Remove friend';

  @override
  String get blockUserButton => 'Block user';

  @override
  String get blockedUsersTitle => 'Blocked users';

  @override
  String get noBlockedUsers => 'No blocked users.';

  @override
  String get unblockButton => 'Unblock';

  @override
  String shareWithTitle(String displayName) {
    return 'Share with $displayName';
  }

  @override
  String get saveButtonLabel => 'Save';

  @override
  String get friendGrantCurrentFront => 'Current front';

  @override
  String get friendGrantMemberList => 'Member list';

  @override
  String get friendGrantMemberDetails => 'Member details';

  @override
  String get friendGrantFrontHistory => 'Front history';

  @override
  String get friendGrantGroups => 'Groups';

  @override
  String get friendGrantNotes => 'Notes';

  @override
  String get friendGrantPolls => 'Polls';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get noRemindersYetTitle => 'No reminders yet';

  @override
  String get noRemindersYetBody =>
      'Create a daily, weekly, or monthly notification reminder.';

  @override
  String get addReminderButton => 'Add reminder';

  @override
  String get notificationSettingsButton => 'Notification settings';

  @override
  String get onStatus => 'on';

  @override
  String reminderSemanticLabel(String title) {
    return 'Reminder $title';
  }

  @override
  String get deleteReminderTooltip => 'Delete reminder';

  @override
  String deleteReminderFor(String title, String schedule) {
    return 'Delete reminder $title, $schedule';
  }

  @override
  String get deleteReminderTitle => 'Delete reminder?';

  @override
  String get deleteReminderBody => 'This reminder will be permanently removed.';

  @override
  String get dailySchedule => 'Daily';

  @override
  String get weeklySchedule => 'Weekly';

  @override
  String get monthlySchedule => 'Monthly';

  @override
  String get afterFrontSchedule => 'After a front starts';

  @override
  String get titleFieldLabel => 'Title';

  @override
  String get scheduleFieldLabel => 'Schedule';

  @override
  String get dayFieldLabel => 'Day';

  @override
  String get daysFieldLabel => 'Days';

  @override
  String get selectAtLeastOneWeekdayError => 'Select at least one day.';

  @override
  String get dayOfMonthFieldLabel => 'Day of month';

  @override
  String get monday => 'Monday';

  @override
  String get tuesday => 'Tuesday';

  @override
  String get wednesday => 'Wednesday';

  @override
  String get thursday => 'Thursday';

  @override
  String get friday => 'Friday';

  @override
  String get saturday => 'Saturday';

  @override
  String get sunday => 'Sunday';

  @override
  String get memberOrFrontLabel => 'Member or front label';

  @override
  String get memberOrFrontHelper => 'Queued until this member or label fronts';

  @override
  String get afterFrontTargetLabel => 'Who should trigger it?';

  @override
  String get afterFrontTargetHelper =>
      'Choose one member, or trigger for any newly started front.';

  @override
  String get afterFrontDelayLabel => 'Delay after fronting';

  @override
  String get afterFrontDelayHelper =>
      'Use 0 for immediately, 90m, or 1h 30m. A number alone means seconds.';

  @override
  String get afterFrontDelayError =>
      'Enter 0 or a positive delay, such as 90m or 1h 30m.';

  @override
  String get anyFrontStartsOption => 'Any front starts';

  @override
  String get timeFieldLabel => 'Time';

  @override
  String get chooseReminderTime => 'Choose reminder time';

  @override
  String get timeFieldHelper => '24-hour local time, like 09:00';

  @override
  String dailyScheduleAt(String time) {
    return 'Daily at $time';
  }

  @override
  String weeklyScheduleAt(String weekday, String time) {
    return 'Weekly on $weekday at $time';
  }

  @override
  String monthlyScheduleAt(int day, String time) {
    return 'Monthly on day $day at $time';
  }

  @override
  String get afterSelectedFrontStarts => 'When any front starts';

  @override
  String get anyFrontStartsTrigger => 'any front starts';

  @override
  String memberFrontsTrigger(String detail) {
    return '$detail fronts';
  }

  @override
  String reminderDelayHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String reminderDelayMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String reminderDelaySeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String afterFrontLabel(String detail) {
    return 'After $detail fronts';
  }

  @override
  String afterFrontDelayedLabel(String delay, String detail) {
    return '$delay after $detail';
  }

  @override
  String get importTitle => 'Import';

  @override
  String get preparingImportPreviewStatus => 'Preparing import preview...';

  @override
  String get importDescription =>
      'Check the preview before importing anything to this device.';

  @override
  String get exportTitle => 'Export';

  @override
  String get exportLocalArchiveTitle => 'Export local archive';

  @override
  String get portableJsonValue => 'unencrypted JSON';

  @override
  String get encryptedExportTitle => 'Encrypted export';

  @override
  String get passwordProtectedFileValue => 'password protected file';

  @override
  String get backupFolderTitle => 'Backup folder';

  @override
  String get manualArchiveSaveValue => 'manual save from archive sheet';

  @override
  String get waitingForFilePicker => 'Waiting for file picker...';

  @override
  String get chooseImportFileTitle => 'Choose import file';

  @override
  String get noFileSelected => 'No file selected.';

  @override
  String readingFileStatus(String fileName) {
    return 'Reading $fileName...';
  }

  @override
  String couldNotReadImportFile(String fileName) {
    return 'Could not read $fileName as an import file.';
  }

  @override
  String get couldNotOpenFilePicker => 'Could not open the file picker.';

  @override
  String get importFileEmpty => 'The selected import file is empty.';

  @override
  String get importFileTooLarge =>
      'The import file is larger than the 32 MiB safety limit. If this is a legitimate export, report it so the limit can be reviewed.';

  @override
  String get oversizedImportWarningTitle => 'Import a file over 32 MiB?';

  @override
  String get oversizedImportWarningBody =>
      'This file is larger than the recommended safety limit. Very large imports can run slowly or run out of memory, especially on older or low-memory devices. A higher 200 MiB limit will apply for this import, and you\'ll need to choose the file again on the next screen.';

  @override
  String get oversizedImportConfirmButton => 'Import anyway';

  @override
  String get importFileInvalidUtf8 =>
      'The import file is not valid UTF-8 text.';

  @override
  String get importFileInvalidZip =>
      'The selected ZIP file is invalid or damaged.';

  @override
  String get importZipTooManyEntries =>
      'The ZIP contains too many entries to import safely. If this is a legitimate export, report it so the limit can be reviewed.';

  @override
  String get importZipExpansionTooLarge =>
      'The ZIP expands beyond the safe import limit. If this is a legitimate export, report it so the limit can be reviewed.';

  @override
  String get importZipUnsupported =>
      'The ZIP contains no supported JSON or avatar files.';

  @override
  String get reportImportIssueButton => 'Report import issue';

  @override
  String get couldNotReadPastedJson => 'Could not read the pasted JSON.';

  @override
  String get exportJsonLabel => 'JSON to import';

  @override
  String get pasteJsonSizeHelp =>
      'Paste up to 32 MiB. Larger exports need a file.';

  @override
  String get unsavedChangesTitle => 'Unsaved changes';

  @override
  String get unsavedChangesBody => 'Save your changes before closing?';

  @override
  String get keepEditingButton => 'Keep editing';

  @override
  String get discardChangesButton => 'Discard changes';

  @override
  String get editReminderTooltip => 'Edit reminder';

  @override
  String editReminderFor(String title, String schedule) {
    return 'Edit reminder $title, $schedule';
  }

  @override
  String get reminderTimeError => 'Enter a valid time, such as 09:00 or 9am.';

  @override
  String get couldNotSaveReminder =>
      'Could not save this reminder. Check whether it still exists and try again.';

  @override
  String get encryptionKeyUnavailableTitle => 'Encryption key unavailable';

  @override
  String get encryptionKeyUnavailableBody =>
      'This device cannot read its local encryption key. Unlock the device and try again. Keep the app\'s files: clearing storage may lose data. A password-protected Pluris Haven archive can be restored on another device.';

  @override
  String get keyStoreTemporarilyUnavailableTitle =>
      'Encryption key temporarily unavailable';

  @override
  String get keyStoreTemporarilyUnavailableBody =>
      'Unlock your device, then try again. Your local files have not been replaced.';

  @override
  String get corruptEncryptionKeyTitle => 'Encryption key cannot be read';

  @override
  String get corruptEncryptionKeyBody =>
      'This device has an invalid encryption key. Keep the app files. Restore a password-protected archive on a fresh installation or another device.';

  @override
  String get restoreFromEncryptedArchiveLabel =>
      'How to restore an encrypted archive';

  @override
  String get recoveryArchiveStepsBody =>
      'On a fresh installation, open Import / Export, choose the encrypted archive and enter its recovery code. Keep this device and its files until you have checked the restored data.';

  @override
  String get waitingForEncryptionKeyTitle => 'Waiting for encryption key';

  @override
  String get waitingForEncryptionKeyBody =>
      'Unlock your device and try again. If the key remains unavailable, restart the app. Keep the app\'s files: clearing storage may lose data.';

  @override
  String get tryAgainButton => 'Try again';

  @override
  String get reminderSavedNotificationFailed =>
      'Reminder saved, but its notification could not be set. Check notification settings.';

  @override
  String get previewPastedJson => 'Preview import';

  @override
  String get waitingForAvatarZip => 'Waiting for avatar ZIP...';

  @override
  String get chooseAvatarZipTitle => 'Choose avatar ZIP';

  @override
  String get noAvatarFileSelected => 'No avatar file selected.';

  @override
  String readingAvatarsStatus(String fileName) {
    return 'Reading avatars from $fileName...';
  }

  @override
  String noAvatarsFoundStatus(String fileName) {
    return 'No avatar images found in $fileName.';
  }

  @override
  String avatarsAttachedStatus(int count, String fileName, String nextStep) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avatars',
      one: '1 avatar',
    );
    return 'Attached $_temp0 from $fileName. $nextStep';
  }

  @override
  String get chooseJsonNext => 'Choose the JSON export next.';

  @override
  String get refreshOrImportNext => 'Refresh or import when ready.';

  @override
  String get encryptedArchiveLoaded =>
      'Encrypted archive loaded. Enter its recovery code or password, then preview.';

  @override
  String previewReadyStatus(String summary) {
    return 'Preview ready: $summary.';
  }

  @override
  String get chooseFileBeforePreview =>
      'Choose or paste a file before previewing.';

  @override
  String get decryptArchiveFailed =>
      'Could not decrypt archive. Check the recovery code or password.';

  @override
  String get fetchingPluralKitData => 'Fetching PluralKit data...';

  @override
  String pluralKitImportFailed(String error) {
    return 'PluralKit import failed: $error';
  }

  @override
  String get pluralKitResponseTooLarge =>
      'PluralKit returned too much data. Import stopped before loading it into memory.';

  @override
  String get chooseFileBeforeRehearsal =>
      'Choose or paste a file before testing restore.';

  @override
  String get rehearsingRestoreStatus =>
      'Testing restore with a temporary local database...';

  @override
  String restoreRehearsalPassedStatus(String summary) {
    return 'Restore test passed: $summary.';
  }

  @override
  String get restoreRehearsalFailedStatus =>
      'Restore test failed. Nothing was imported.';

  @override
  String preparingImportStatus(String source) {
    return 'Preparing $source import...';
  }

  @override
  String writingImportStatus(String summary) {
    return 'Writing $summary...';
  }

  @override
  String get importCancelledStatus => 'Import cancelled.';

  @override
  String importingStatus(String summary) {
    return 'Importing $summary...';
  }

  @override
  String get importCompleteStatus => 'Import complete.';

  @override
  String get importFailedJobsStatus =>
      'Import failed. Check recent jobs below.';

  @override
  String importFailedStatus(String error) {
    return 'Import failed: $error';
  }

  @override
  String sourceImportComplete(String source) {
    return '$source import complete';
  }

  @override
  String get enterExportPassphrase =>
      'Enter the recovery code or password first.';

  @override
  String get importSetupTitle => 'Import a file';

  @override
  String get uploadFileButton => 'Choose file';

  @override
  String get chooseAnotherFileButton => 'Choose another file';

  @override
  String get pasteJsonTooltip => 'Paste JSON';

  @override
  String get attachAvatarsButton => 'Attach avatars';

  @override
  String avatarsAttachedButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avatars attached',
      one: '1 avatar attached',
    );
    return '$_temp0';
  }

  @override
  String get serviceFieldLabel => 'Service';

  @override
  String get matchStrategyFieldLabel => 'When a match exists';

  @override
  String get pluralKitTokenHelper =>
      'Used for this fetch only. It is not saved or logged.';

  @override
  String get passphraseFieldLabel => 'Recovery code or password';

  @override
  String get importPassphraseHelper =>
      'Used locally to decrypt the preview and import.';

  @override
  String get retainRawImportPayloadsTitle => 'Keep original source collections';

  @override
  String get retainRawImportPayloadsDescription =>
      'Keeps encrypted copies of unsupported source collections for future export or debugging. Leave off to import only mapped records.';

  @override
  String get retainPluralPortPayloadsDescription =>
      'Required for PluralPort: unsupported and underspecified records stay encrypted so they are not silently discarded.';

  @override
  String get inputLabel => 'Input';

  @override
  String get archiveImportJobType => 'Archive import';

  @override
  String get dedupeLabel => 'Match existing records';

  @override
  String get previewImportButton => 'Preview import';

  @override
  String get refreshPreviewButton => 'Refresh preview';

  @override
  String get chooseServiceStatus => 'Choose service';

  @override
  String serviceDetectedStatus(String service) {
    return '$service detected';
  }

  @override
  String get waitingForDetection => 'waiting for detection';

  @override
  String get importSourcePlurisHavenArchive => 'Pluris Haven archive';

  @override
  String get importSourceSimplyPlural => 'Simply Plural';

  @override
  String get importSourcePluralKitFile => 'PluralKit file';

  @override
  String get importSourcePluralKitLive => 'PluralKit live';

  @override
  String get importSourceTupperbox => 'Tupperbox';

  @override
  String get importSourcePluralSpace => 'PluralSpace';

  @override
  String get importSourceOpenPlural => 'OpenPlural';

  @override
  String get importSourcePluralPort => 'PluralPort';

  @override
  String get importSourcePrism => 'Prism';

  @override
  String get importSourceAmpersand => 'Ampersand';

  @override
  String get importInputFile => 'File';

  @override
  String get importInputLiveToken => 'Live token';

  @override
  String get importInputEncryptedFile => 'Encrypted file';

  @override
  String get importDedupePlurisHaven =>
      'local IDs, PluralKit IDs, normalised names';

  @override
  String get importDedupeSimplyPlural =>
      'Simply Plural IDs, PluralKit IDs, normalised names';

  @override
  String get importDedupePluralKitFile =>
      'PluralKit UUIDs, PluralKit short IDs, normalised names';

  @override
  String get importDedupePluralKitLive =>
      'PluralKit UUIDs, PluralKit short IDs';

  @override
  String get importDedupeTupperbox => 'Tupperbox IDs, normalised names';

  @override
  String get importDedupePluralSpace => 'PluralSpace IDs, normalised names';

  @override
  String get importDedupeOpenPlural =>
      'OpenPlural IDs, source IDs, PluralKit IDs, normalised names';

  @override
  String get importDedupePluralPort =>
      'PluralPort IDs, source IDs, normalised names';

  @override
  String get importDedupePrism => 'Prism IDs, normalised names';

  @override
  String get importDedupeAmpersand => 'Ampersand UUIDs, normalised names';

  @override
  String get importConflictPrompt => 'Ask how to handle matches';

  @override
  String get importPreservesLocalProfile =>
      'Your local system profile will stay unchanged.';

  @override
  String get nativeImportUpdatesProfile =>
      'Update existing matches will replace your local system profile.';

  @override
  String get systemProfileConflictBody =>
      'This archive includes a system profile. Updating matches replaces your local profile. Other choices leave it unchanged.';

  @override
  String get archivePreferencesConflictBody =>
      'Some app preferences differ from settings already saved on this device.';

  @override
  String get nativeImportPreferencesPolicy =>
      'For app preferences, Skip matches and Create duplicates keep settings you already have. Update existing replaces matching settings. Only portable preferences are imported.';

  @override
  String get importConflictCreate => 'Create new records';

  @override
  String get importConflictSkip => 'Skip existing matches';

  @override
  String get importConflictUpdate => 'Update existing matches';

  @override
  String get importPlanStatusReady => 'ready';

  @override
  String get importPlanStatusNext => 'next';

  @override
  String get importPlanStatusPlanned => 'planned';

  @override
  String importPlanTitle(String source) {
    return 'About $source imports';
  }

  @override
  String get importPlanOfflinePreview => 'offline preview';

  @override
  String get importPlanNeedsNetwork => 'needs network';

  @override
  String get importReasonPrismExtension => '.prism file extension';

  @override
  String get importReasonPlurisFileName =>
      'filename looks like a Pluris Haven archive';

  @override
  String get importReasonSimplyPluralFileName =>
      'filename looks like a Simply Plural export';

  @override
  String get importReasonPluralKitFileName =>
      'filename looks like a PluralKit export';

  @override
  String get importReasonTupperboxFileName =>
      'filename looks like a Tupperbox export';

  @override
  String get importReasonPluralSpaceFileName =>
      'filename looks like a PluralSpace export';

  @override
  String get importReasonOpenPluralFileName =>
      'filename looks like an OpenPlural export';

  @override
  String get importReasonPluralPortFileName =>
      'filename looks like a PluralPort export';

  @override
  String get importReasonChooseAfterUpload => 'pick a service after upload';

  @override
  String get importReasonEncryptedPlurisArchive =>
      'file is an encrypted Pluris Haven archive';

  @override
  String get importReasonLocalPlurisArchive =>
      'file is a Pluris Haven local archive';

  @override
  String get importReasonTupperboxFields =>
      'file contains Tupperbox-style roster fields';

  @override
  String get importReasonPluralKitFields =>
      'file contains PluralKit-style members and switches';

  @override
  String get importReasonSimplyPluralFields =>
      'file contains Simply Plural fronting fields';

  @override
  String get importReasonPluralSpaceMarkers =>
      'file contains PluralSpace markers';

  @override
  String get importReasonAmpersandMarkers =>
      'file contains Ampersand database markers';

  @override
  String get importReasonOpenPluralMarkers =>
      'file contains OpenPlural v0.1 markers';

  @override
  String get importReasonPluralPortMarkers =>
      'file contains PluralPort Draft v0.1 markers';

  @override
  String get importReasonAmbiguousMemberGroupJson =>
      'member/group JSON found, choose the source to confirm';

  @override
  String get importReasonUnrecognised => 'could not recognise this file yet';

  @override
  String get importCountMembers => 'members';

  @override
  String get importCountMember => 'member';

  @override
  String get importCountGroups => 'groups';

  @override
  String get importCountGroup => 'group';

  @override
  String get importCountNotes => 'notes';

  @override
  String get importCountJournals => 'journals';

  @override
  String get importCountMessages => 'messages';

  @override
  String get importCountReminders => 'reminders';

  @override
  String get importCountTags => 'tags';

  @override
  String get importCountCustomFields => 'custom fields';

  @override
  String get importCountPolls => 'polls';

  @override
  String get importCountFrontHistory => 'front history';

  @override
  String get importCountNotifications => 'notifications';

  @override
  String get importCountPreferences => 'preferences';

  @override
  String get importCountCustomFronts => 'custom fronts';

  @override
  String get importCountSwitches => 'switches';

  @override
  String get importCountFrontIntervals => 'front intervals';

  @override
  String get importCountTuppers => 'tuppers';

  @override
  String get importCountAvatars => 'avatars';

  @override
  String get importCountFronts => 'fronts';

  @override
  String get importCountGroupMembers => 'group memberships';

  @override
  String get importCountCustomFieldValues => 'custom field values';

  @override
  String get importCountChatCategories => 'chat categories';

  @override
  String get importCountChatChannels => 'chat channels';

  @override
  String get importCountMemberTags => 'member tags';

  @override
  String get importCountContentRevisions => 'content revisions';

  @override
  String get importCountPollOptions => 'poll options';

  @override
  String get importCountPollVotes => 'poll votes';

  @override
  String get importCountPollMemberVotes => 'member votes';

  @override
  String get importCountPollVoteEvents => 'poll vote events';

  @override
  String get importCountFrontMembers => 'front memberships';

  @override
  String get importCountFrontAuditEvents => 'front audit events';

  @override
  String get importCountNamedFrontMembers => 'saved-front memberships';

  @override
  String get importCountPrivacyBuckets => 'privacy buckets';

  @override
  String get importCountPrivacyBucketMembers => 'privacy-bucket memberships';

  @override
  String get importCountAvatarReferences => 'avatar references';

  @override
  String get importCountAvatarAssets => 'avatar files';

  @override
  String get importCountImportRecords => 'import records';

  @override
  String get importCountImportRecord => 'import record';

  @override
  String importCountPreservedSourceCollections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'preserved source collections',
      one: 'preserved source collection',
    );
    return '$_temp0';
  }

  @override
  String get importCountNotificationEvents => 'notification events';

  @override
  String importCountOther(String name) {
    return '$name';
  }

  @override
  String importCountPill(String label, int count) {
    return '$label: $count';
  }

  @override
  String get importStepReadArchiveTitle => 'Read archive';

  @override
  String get importStepReadPlurisArchiveDetail =>
      'Accept a Pluris Haven local archive JSON export.';

  @override
  String get importStepValidateFormatTitle => 'Validate format';

  @override
  String get importStepValidatePlurisArchiveDetail =>
      'Check that this is a supported Pluris Haven archive.';

  @override
  String get importStepReviewContentsTitle => 'Review contents';

  @override
  String get importStepReviewPlurisArchiveDetail =>
      'Show local members, groups, journals, notes, fronts, tags, polls, and preferences before writing.';

  @override
  String get importStepRestoreLocallyTitle => 'Restore locally';

  @override
  String get importStepRestorePlurisArchiveDetail =>
      'Save selected records and remember which items were imported.';

  @override
  String get importStepReadExportTitle => 'Read export';

  @override
  String get importStepReadSimplyPluralDetail =>
      'Accept a Simply Plural JSON export or backup archive.';

  @override
  String get importStepNormalizeFieldsTitle => 'Prepare records';

  @override
  String get importStepNormalizeSimplyPluralDetail =>
      'Prepare members, groups, custom fields, custom fronts and notes for this app.';

  @override
  String get importStepPrepareAvatarsTitle => 'Prepare avatars';

  @override
  String get importStepPrepareSimplyPluralAvatarsDetail =>
      'Use avatars from the export when available. Remote avatar links may be downloaded during import.';

  @override
  String get importStepReviewMatchesTitle => 'Review matches';

  @override
  String get importStepReviewSimplyPluralDetail =>
      'Show creates, skips, and updates before writing.';

  @override
  String get importStepWriteLocallyTitle => 'Write locally';

  @override
  String get importStepWriteSimplyPluralDetail =>
      'Save the selected records and remember their source IDs for later imports.';

  @override
  String get importStepReadPluralKitFileDetail =>
      'Accept a PluralKit JSON export file.';

  @override
  String get importStepBuildRosterTitle => 'Build roster';

  @override
  String get importStepBuildPluralKitRosterDetail =>
      'Prepare members, groups, avatars, descriptions and proxy settings.';

  @override
  String get importStepConvertSwitchesTitle => 'Convert switches';

  @override
  String get importStepConvertPluralKitSwitchesDetail =>
      'Add PluralKit switches to local front history.';

  @override
  String get importStepReviewPluralKitFileDetail =>
      'Match existing members by PluralKit ID or name before saving.';

  @override
  String get importStepValidateTokenTitle => 'Validate token';

  @override
  String get importStepValidatePluralKitTokenDetail =>
      'Check the token with PluralKit before fetching data.';

  @override
  String get importStepFetchRosterTitle => 'Fetch roster';

  @override
  String get importStepFetchPluralKitRosterDetail =>
      'Read members and groups from the PluralKit API.';

  @override
  String get importStepFetchSwitchesTitle => 'Fetch switches';

  @override
  String get importStepFetchPluralKitSwitchesDetail =>
      'Fetch switches in batches to stay within PluralKit\'s limits.';

  @override
  String get importStepReviewPluralKitLiveDetail =>
      'Match existing members by their PluralKit IDs before saving.';

  @override
  String get importStepReadRosterTitle => 'Read roster';

  @override
  String get importStepReadTupperboxDetail => 'Accept a Tupperbox export file.';

  @override
  String get importStepMapTuppersTitle => 'Map tuppers';

  @override
  String get importStepMapTupperboxDetail =>
      'Prepare Tupperbox members with names, avatars, brackets and descriptions.';

  @override
  String get importStepReviewTupperboxDetail =>
      'Match existing members by Tupperbox ID or name before saving.';

  @override
  String get importStepReadPluralSpaceDetail =>
      'Accept a PluralSpace export file.';

  @override
  String get importStepMapRecordsTitle => 'Map records';

  @override
  String get importStepMapPluralSpaceDetail =>
      'Prepare any members, groups, notes and fronting history in the file.';

  @override
  String get importStepReviewPluralSpaceDetail =>
      'Match existing members by source ID or name before saving.';

  @override
  String get importStepReadOpenPluralDetail =>
      'Accept an OpenPlural v0.1 JSON export or archive.';

  @override
  String get importStepMapOpenPluralDetail =>
      'Prepare members, groups, custom fields, notes, boards, reminders, polls and fronting history.';

  @override
  String get importStepReviewOpenPluralDetail =>
      'Match existing members by OpenPlural ID, PluralKit ID or name before saving.';

  @override
  String get importStepReadPluralPortDetail =>
      'Accept a PluralPort Draft v0.1 JSON file.';

  @override
  String get importStepMapPluralPortDetail =>
      'Prepare systems, members and fronts. Keep other records for later export.';

  @override
  String get importStepReviewPluralPortDetail =>
      'Match existing members by PluralPort ID or name. Show unsupported data before saving.';

  @override
  String get importStepChoosePrismTitle => 'Choose .prism file';

  @override
  String get importStepChoosePrismDetail => 'Accept an encrypted Prism export.';

  @override
  String get importStepDecryptPreviewTitle => 'Decrypt preview';

  @override
  String get importStepDecryptPrismDetail =>
      'Read a preview on this device without saving the passphrase.';

  @override
  String get importStepReviewPrismDetail =>
      'Match existing members by Prism ID or name before saving.';

  @override
  String get importStepReadAmpersandDetail =>
      'Accept an Ampersand JSON database export.';

  @override
  String get importStepMapAmpersandDetail =>
      'Prepare members, custom fields, front history, journals and notes.';

  @override
  String get importStepReviewAmpersandDetail =>
      'Match existing members by Ampersand ID or name before saving.';

  @override
  String get importPrivacyPreviewBeforeWrite =>
      'Preview happens before records are saved.';

  @override
  String get importPrivacyLocalBackupRestore =>
      'This is the backup and restore path for local data.';

  @override
  String get importPrivacySimplyPluralDedupe =>
      'On re-import, members are matched by Simply Plural ID, PluralKit ID or name, in that order.';

  @override
  String get importPrivacySimplyPluralAvatars =>
      'Avatar ZIPs stay offline. Remote avatar URLs may be fetched during import so they can be stored locally.';

  @override
  String get importPrivacyPluralKitIdentifiers =>
      'PluralKit IDs are kept so later imports can match the same records.';

  @override
  String get importPrivacyPluralKitSwitches =>
      'Switch logs become local front history intervals.';

  @override
  String get importPrivacyPluralKitTokenEphemeral =>
      'The pk;token is used for the import request only.';

  @override
  String get importPrivacyPluralKitLiveNetwork =>
      'Live import needs network access, but the preview and write still happen locally.';

  @override
  String get importPrivacyTupperboxIdentifiers =>
      'Tupperbox IDs are retained only for dedupe and future re-imports.';

  @override
  String get importPrivacyTupperboxProxyMetadata =>
      'Proxy patterns can be imported later as optional metadata.';

  @override
  String get importPrivacyPluralSpaceIdentifiers =>
      'PluralSpace source IDs are kept as import identifiers.';

  @override
  String get importPrivacyPluralSpaceUnknownFields =>
      'Unknown fields are kept in the preview until a mapper exists.';

  @override
  String get importPrivacyOpenPluralIdentifiers =>
      'OpenPlural and source identifiers are retained for re-import dedupe.';

  @override
  String get importPrivacyOpenPluralExtensions =>
      'Unsupported OpenPlural extension data is retained as encrypted raw source payloads.';

  @override
  String get importPrivacyPluralPortIdentifiers =>
      'PluralPort file-local and source identifiers are retained for re-import dedupe.';

  @override
  String get importPrivacyPluralPortExtensions =>
      'Unsupported and underspecified PluralPort records, extensions, and source references are retained as encrypted raw source payloads.';

  @override
  String get importPrivacyPrismPassphraseMemoryOnly =>
      'The passphrase is only used to decrypt the import in memory.';

  @override
  String get importPrivacyPrismIdentifiers =>
      'Prism source IDs are kept for re-import dedupe.';

  @override
  String get importPrivacyAmpersandIdentifiers =>
      'Ampersand UUIDs are kept as import identifiers.';

  @override
  String get importPrivacyAmpersandCustomFields =>
      'Custom field values are imported as plain text.';

  @override
  String get importStageParse => 'parse';

  @override
  String get importStageDecrypt => 'decrypt';

  @override
  String get importStageValidate => 'validate';

  @override
  String get importStagePreview => 'preview';

  @override
  String get importStageNormalize => 'normalise';

  @override
  String get importStagePreserve => 'preserve';

  @override
  String get importStageAvatars => 'avatars';

  @override
  String importDiagnosticJsonParseFailed(String error) {
    return 'Could not parse JSON: $error';
  }

  @override
  String get importDiagnosticExpectedTopLevelObject =>
      'Expected a JSON object at the top level.';

  @override
  String get importDiagnosticPrismNeedsDecryption =>
      'Prism preview needs encrypted file decryption first.';

  @override
  String get importDiagnosticNotPlurisArchive =>
      'This is not a Pluris Haven local archive.';

  @override
  String importDiagnosticUnsupportedArchiveVersion(String version) {
    return 'Unsupported archive version: $version.';
  }

  @override
  String get importDiagnosticLegacyGroupSubsystemMissing =>
      'This older backup did not record which groups were subsystems. Check your groups after importing.';

  @override
  String importDiagnosticInvalidPortableFormat(String error) {
    return 'Could not validate this import format: $error';
  }

  @override
  String importDiagnosticFoundMembersAndFronts(int members, int fronts) {
    return 'Found $members members and $fronts fronts.';
  }

  @override
  String get importDiagnosticRecognizedRecords =>
      'Recognised records can be imported into the local archive.';

  @override
  String get importDiagnosticNoImportableRecords =>
      'No importable records were recognised.';

  @override
  String importDiagnosticPreservedRawPayloads(int count, String collections) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count original source collections',
      one: '1 original source collection',
    );
    return 'Kept $_temp0$collections. You can export them later, but they do not appear as members, notes or messages.';
  }

  @override
  String importDiagnosticCollectionNames(String names) {
    return ': $names';
  }

  @override
  String importDiagnosticCollectionNamesWithMore(String names, int count) {
    return ': $names, +$count more';
  }

  @override
  String get importDiagnosticRemoteAvatarsWithoutZip =>
      'Avatar links may be downloaded during import so they can be kept locally. Attach the Simply Plural avatar ZIP to avoid remote avatar fetches.';

  @override
  String importDiagnosticBestEffort(String source) {
    return '$source import is best-effort. Review after import.';
  }

  @override
  String importDiagnosticSkippedExpectedObject(String record, int index) {
    return 'Skipped $record #$index: expected an object.';
  }

  @override
  String importDiagnosticSkippedMissingFields(
    String record,
    int index,
    String fields,
  ) {
    return 'Skipped $record #$index: missing $fields.';
  }

  @override
  String importDiagnosticIgnoredMissingRelation(
    String ownerKind,
    String owner,
    String relationKind,
    String relation,
  ) {
    return '$ownerKind \"$owner\" kept; missing $relationKind \"$relation\" link was dropped.';
  }

  @override
  String importDiagnosticIgnoredSelfParent(String group) {
    return 'Group \"$group\" ignored itself as its parent.';
  }

  @override
  String importDiagnosticReminderMissingMember(int index) {
    return 'Reminder #$index references a member that was not imported; the reminder was disabled.';
  }

  @override
  String importDiagnosticPollTooFewOptions(String question) {
    return 'Skipped poll \"$question\": fewer than two usable options.';
  }

  @override
  String importDiagnosticIgnoredMissingReference(
    String record,
    String relation,
    String value,
  ) {
    return 'Ignored missing $relation reference \"$value\" in $record.';
  }

  @override
  String importDiagnosticNamedRecord(String kind, String name) {
    return '$kind \"$name\"';
  }

  @override
  String get importTermMember => 'member';

  @override
  String get importTermMemberSentenceStart => 'Member';

  @override
  String get importTermPrivacyBucket => 'privacy bucket';

  @override
  String get importTermIdOrName => 'ID or name';

  @override
  String get importTermName => 'name';

  @override
  String get importTermGroup => 'group';

  @override
  String get importTermGroupSentenceStart => 'Group';

  @override
  String get importTermCustomFront => 'custom front';

  @override
  String get importTermLabel => 'label';

  @override
  String get importTermCustomField => 'custom field';

  @override
  String get importTermCustomFieldValue => 'custom field value';

  @override
  String get importTermNote => 'note';

  @override
  String get importTermTitleAndBody => 'title and body';

  @override
  String get importTermJournal => 'journal';

  @override
  String get importTermChatChannel => 'chat channel';

  @override
  String get importTermChatCategory => 'chat category';

  @override
  String get importTermMessage => 'message';

  @override
  String get importTermBody => 'body';

  @override
  String get importTermReminder => 'reminder';

  @override
  String get importTermTitleOrSchedule => 'title or schedule';

  @override
  String get importTermPoll => 'poll';

  @override
  String get importTermQuestion => 'question';

  @override
  String get importTermFront => 'front';

  @override
  String get importTermFrontSentenceStart => 'Front';

  @override
  String get importTermStartTime => 'start time';

  @override
  String get importTermMemberIdsOrCustomLabel => 'member IDs or custom label';

  @override
  String get importTermImportedRecord => 'the imported record';

  @override
  String get importTermParent => 'parent';

  @override
  String get importTermSystemName => 'system name';

  @override
  String get importTermMemberName => 'member name';

  @override
  String get importTermMemberPronouns => 'member pronouns';

  @override
  String get importTermMemberBirthday => 'member birthday';

  @override
  String get importTermMemberEmoji => 'member emoji';

  @override
  String get importTermMemberDescription => 'member description';

  @override
  String get importTermAvatarUrl => 'avatar URL';

  @override
  String get importTermGroupName => 'group name';

  @override
  String get importTermCustomFieldName => 'custom field name';

  @override
  String get importTermCustomFieldConfiguration => 'custom field configuration';

  @override
  String get importTermContentTitle => 'content title';

  @override
  String get importTermLongTextField => 'long text field';

  @override
  String get importTermJournalBody => 'journal body';

  @override
  String get importTermMessageBody => 'message body';

  @override
  String get importTermReminderTitle => 'reminder title';

  @override
  String get importTermReminderBody => 'reminder body';

  @override
  String get importTermReminderSchedule => 'reminder schedule';

  @override
  String get importTermPollQuestion => 'poll question';

  @override
  String get importTermPollDescription => 'poll description';

  @override
  String get importTermPollOption => 'poll option';

  @override
  String get importTermPollOptionList => 'poll option list';

  @override
  String get importTermFrontStatusNote => 'front status note';

  @override
  String importDiagnosticFrontReversed(int index) {
    return 'Front #$index ended before it started; swapped start and end.';
  }

  @override
  String importDiagnosticStringClamped(int count, String field, int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ${field}s will be shortened',
      one: '1 $field will be shortened',
    );
    return '$_temp0 to $limit characters.';
  }

  @override
  String importDiagnosticListClamped(int count, String field, int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ${field}s will be trimmed',
      one: '1 $field will be trimmed',
    );
    return '$_temp0 to $limit entries.';
  }

  @override
  String get previewTitle => 'Preview';

  @override
  String get noRecordsFound => 'no records found';

  @override
  String get rehearsingButton => 'Testing restore...';

  @override
  String get runRestoreRehearsalButton => 'Test restore';

  @override
  String get importingButton => 'Importing...';

  @override
  String get importArchiveButton => 'Import';

  @override
  String get restoreRehearsalPassed => 'Restore test passed';

  @override
  String get restoreRehearsalFailed => 'Restore test failed';

  @override
  String get restoreRehearsalPassedBody =>
      'Imported into a temporary local database. Nothing was written to your app data.';

  @override
  String get restoreRehearsalFailedBody =>
      'The archive could not be restored safely.';

  @override
  String restoreStatusSemanticLabel(String title, String body, String counts) {
    return 'Restore status: $title. $body$counts';
  }

  @override
  String get importReadyStatus => 'Import ready.';

  @override
  String importStatusSemanticLabel(String status) {
    return 'Import status: $status';
  }

  @override
  String get recentJobsTitle => 'Recent jobs';

  @override
  String get noneStatus => 'none';

  @override
  String get noImportsQueued => 'No imports queued yet.';

  @override
  String get tapForDetails => 'tap for details';

  @override
  String importJobSemanticLabel(String title, String status) {
    return 'Import job $title, $status. Double tap for details.';
  }

  @override
  String get encryptedArchiveLockedPreview =>
      'Enter the recovery code or password, then preview the archive.';

  @override
  String couldNotDecryptArchive(String error) {
    return 'Could not decrypt archive: $error';
  }

  @override
  String get conflictsFoundTitle => 'Conflicts found';

  @override
  String memberConflictCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String groupConflictCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groups',
      one: '1 group',
    );
    return '$_temp0';
  }

  @override
  String frontConflictCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count front-history entries',
      one: '1 front-history entry',
    );
    return '$_temp0';
  }

  @override
  String get listAnd => ' and ';

  @override
  String importConflictsBody(String conflicts, String source) {
    return 'This $source import matches existing local data: $conflicts.\n\nChoose how to handle the import.';
  }

  @override
  String get skipMatchesButton => 'Skip matches';

  @override
  String get createDuplicatesButton => 'Create duplicates';

  @override
  String get updateExistingButton => 'Update existing';

  @override
  String get encryptedExportDescription =>
      'Saves an encrypted archive protected by a recovery code generated on this device. The code is not stored, so a lost code cannot be recovered.';

  @override
  String get generatedRecoveryCodeFieldLabel => 'Generated recovery code';

  @override
  String get confirmRecoveryCodeFieldLabel => 'Re-enter recovery code';

  @override
  String get generateRecoveryCodeButton => 'Generate recovery code';

  @override
  String get generateRecoveryCodeFirst => 'Generate a recovery code first.';

  @override
  String get generatedRecoveryCodeStatus =>
      'Save this code in your password manager, then re-enter it below.';

  @override
  String get copyRecoveryCodeButton => 'Copy recovery code';

  @override
  String get copyRecoveryCodeTitle => 'Copy recovery code?';

  @override
  String get copyRecoveryCodeWarning =>
      'Clipboard history and other apps may keep this code. Anyone with the code and archive can read your data.';

  @override
  String get recoveryCodeCopied =>
      'Recovery code copied. Clear it from your clipboard when finished.';

  @override
  String get recoveryCodeCopyFailed =>
      'Could not copy the recovery code. You can still write it down.';

  @override
  String get showRecoveryCodeTooltip => 'Show recovery code';

  @override
  String get hideRecoveryCodeTooltip => 'Hide recovery code';

  @override
  String get showImportSecretTooltip => 'Show recovery code or password';

  @override
  String get hideImportSecretTooltip => 'Hide recovery code or password';

  @override
  String encryptedExportStatusSemanticLabel(String status) {
    return 'Encrypted export status: $status';
  }

  @override
  String get encryptingArchiveButton => 'Encrypting...';

  @override
  String get saveEncryptedFileButton => 'Save encrypted file';

  @override
  String get recoveryCodesDoNotMatch => 'Recovery codes do not match.';

  @override
  String get buildingArchiveStatus => 'Building archive...';

  @override
  String get encryptingArchiveStatus => 'Encrypting archive...';

  @override
  String get saveEncryptedArchiveDialogTitle =>
      'Save encrypted Pluris Haven archive';

  @override
  String get encryptedArchiveSaved => 'Encrypted archive saved.';

  @override
  String get saveCancelled => 'Save cancelled.';

  @override
  String couldNotSaveEncryptedArchive(String error) {
    return 'Could not save encrypted archive: $error';
  }

  @override
  String get localArchiveTitle => 'Local archive';

  @override
  String get localArchiveDescription =>
      'Unencrypted JSON export for backup or migration. It includes local members, groups, journals, notes, fronts, tags, polls, custom fields, and app preferences.';

  @override
  String get localArchiveContentsHidden =>
      'Archive contents are hidden here for privacy. Save the JSON file to inspect it.';

  @override
  String get buildingLocalArchiveSemanticLabel =>
      'Building local archive. Please wait.';

  @override
  String get buildingLocalArchiveStatus => 'Building local archive...';

  @override
  String archiveErrorSemanticLabel(String error) {
    return 'Archive error: $error';
  }

  @override
  String couldNotBuildArchive(String error) {
    return 'Could not build archive: $error';
  }

  @override
  String get saveJsonFileButton => 'Save JSON file';

  @override
  String get savePluralPortFileButton => 'Save PluralPort file';

  @override
  String get copyJsonButton => 'Copy JSON';

  @override
  String get copyPlainArchiveWarningTitle => 'Copy unencrypted archive?';

  @override
  String get copyPlainArchiveWarningBody =>
      'This archive contains your local data in plain text. Clipboard history, keyboards, and other apps may retain it. Save an encrypted file instead if you need to keep it private.';

  @override
  String get copyPlainArchiveConfirmButton => 'Copy unencrypted archive';

  @override
  String get archiveTooLargeToCopy =>
      'This archive is too large to copy reliably. Save it as a JSON file instead.';

  @override
  String get savePlainArchiveWarningTitle => 'Save unencrypted archive?';

  @override
  String get savePlainArchiveWarningBody =>
      'Anyone who gets this file can read your local data. Save an encrypted file instead if you need to keep it private.';

  @override
  String get savePlainArchiveConfirmButton => 'Save unencrypted archive';

  @override
  String get archiveCopied => 'Archive copied';

  @override
  String couldNotCopyArchive(String error) {
    return 'Could not copy archive: $error';
  }

  @override
  String get saveArchiveDialogTitle => 'Save Pluris Haven archive';

  @override
  String get savePluralPortDialogTitle => 'Save PluralPort file';

  @override
  String get archiveSaved => 'Archive saved';

  @override
  String get pluralPortFileSaved => 'PluralPort file saved';

  @override
  String couldNotSavePluralPortFile(String error) {
    return 'Could not save PluralPort file: $error';
  }

  @override
  String couldNotSaveArchive(String error) {
    return 'Could not save archive: $error';
  }

  @override
  String get sourceFieldLabel => 'Source';

  @override
  String get createdFieldLabel => 'Created';

  @override
  String get updatedFieldLabel => 'Updated';

  @override
  String get noJobErrorRecorded => 'No error recorded for this job.';

  @override
  String get errorTitle => 'Error';

  @override
  String get previewNoticeTitle => 'Before importing';

  @override
  String get fullErrorCopied => 'Full error copied';

  @override
  String get copyFullButton => 'Copy full';

  @override
  String get jobErrorPreviewTruncated =>
      'Showing a safe preview. The full error is too large to render here.';

  @override
  String truncatedCharacters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters',
      one: '1 character',
    );
    return '...truncated $_temp0';
  }

  @override
  String get searchNotesHint => 'Search notes';

  @override
  String get notesTitle => 'Notes';

  @override
  String get allFilter => 'All';

  @override
  String get memberFilter => 'Member';

  @override
  String get systemFilter => 'System';

  @override
  String get noNotesYet => 'No notes yet';

  @override
  String get noMatchingNotes => 'No matching notes';

  @override
  String get notesEmptyBody =>
      'Local notes can be attached to members or kept general.';

  @override
  String get tryAnotherSearchOrFilter => 'Try another search or filter.';

  @override
  String get addNoteButton => 'Add note';

  @override
  String get deleteNoteTooltip => 'Delete note';

  @override
  String deleteNoteForTooltip(String name, String id) {
    return 'Delete note $name ($id)';
  }

  @override
  String deleteNoteForTitle(String name) {
    return 'Delete note $name';
  }

  @override
  String get deleteNoteTitle => 'Delete note?';

  @override
  String get deleteNoteBody => 'This note will be permanently removed.';

  @override
  String get systemNoteLabel => 'System note';

  @override
  String get unknownMemberNoteLabel => 'Unknown member note';

  @override
  String memberNoteLabel(String name) {
    return '$name note';
  }

  @override
  String get editNoteTitle => 'Edit note';

  @override
  String get forFieldLabel => 'For';

  @override
  String get noteFieldLabel => 'Note';

  @override
  String get saveNoteButton => 'Save note';

  @override
  String get frontAuditHistoryButton => 'Change history';

  @override
  String get frontAuditHistoryTitle => 'Front change history';

  @override
  String get noFrontAuditEvents => 'No recorded changes yet.';

  @override
  String get markdownPreviewButton => 'Preview';

  @override
  String get markdownEditButton => 'Edit';

  @override
  String get revisionHistoryButton => 'History';

  @override
  String get revisionHistoryTitle => 'Revision history';

  @override
  String get noRevisionsYet => 'No earlier revisions yet.';

  @override
  String get restoreRevisionButton => 'Restore this revision';

  @override
  String get pinRevisionTooltip => 'Pin revision';

  @override
  String get unpinRevisionTooltip => 'Unpin revision';

  @override
  String get revisionRestored => 'Revision restored.';

  @override
  String get pollsTitle => 'Polls';

  @override
  String openPollCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open',
      one: '1 open',
      zero: 'none open',
    );
    return '$_temp0';
  }

  @override
  String pollDuplicateQuestionLabel(String question, int position, int total) {
    return '$question, poll $position of $total';
  }

  @override
  String get pollOpenStatus => 'Open';

  @override
  String get pollClosedStatus => 'Closed';

  @override
  String get noPollsYet => 'No polls yet';

  @override
  String get pollsEmptyBody => 'Create a local vote for system decisions.';

  @override
  String get createPollButton => 'Create poll';

  @override
  String pollSelectionSummary(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$kind - $_temp0';
  }

  @override
  String get closeButton => 'Close';

  @override
  String get deletePollTooltip => 'Delete poll';

  @override
  String get deletePollTitle => 'Delete poll?';

  @override
  String get deletePollBody =>
      'This poll and its local responses will be removed.';

  @override
  String get questionFieldLabel => 'Question';

  @override
  String get descriptionFieldLabel => 'Description';

  @override
  String get pollDescriptionHelper => 'Optional context for the vote';

  @override
  String get votingFieldLabel => 'Voting';

  @override
  String get pollVoteModeLabel => 'Vote mode';

  @override
  String get pollSharedChoiceLabel => 'Shared system choice';

  @override
  String get pollMemberVoteLabel => 'Votes by member';

  @override
  String get pollVoteAsMemberLabel => 'Vote as member';

  @override
  String get pollChooseMemberHint => 'Choose a member';

  @override
  String get pollCouldNotVote => 'Could not record this vote. Try again.';

  @override
  String importDiagnosticOrphanedFrontReferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count front links refer to missing sessions or members',
      one: '1 front link refers to a missing session or member',
    );
    return '$_temp0. The affected history may appear without a member after import.';
  }

  @override
  String pollVoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count votes',
      one: '1 vote',
    );
    return '$_temp0';
  }

  @override
  String pollOptionFieldLabel(int number) {
    return 'Option $number';
  }

  @override
  String get addPollOptionButton => 'Add option';

  @override
  String get savePollButton => 'Save poll';

  @override
  String get pollNeedsTwoOptions => 'Add at least two different options.';

  @override
  String get singleChoicePollKind => 'Single choice';

  @override
  String get multipleChoicePollKind => 'Multiple choice';

  @override
  String get pollFrontersOnlyLabel =>
      'Only currently-fronting members can vote';

  @override
  String get pollFrontersOnlyHelper =>
      'Voting stays unavailable until at least one member is fronting.';

  @override
  String get pollVoteHistoryButton => 'Vote history';

  @override
  String get pollVoteHistoryTitle => 'Vote history';

  @override
  String get noPollVoteEvents => 'No vote changes recorded yet.';

  @override
  String get unknownPollOptionLabel => 'Unknown option';

  @override
  String get pollVoteSelected => 'selected';

  @override
  String get pollVoteCleared => 'cleared';

  @override
  String pollVoteEventLabel(String option, String action) {
    return '$option: $action';
  }

  @override
  String get searchJournalsHint => 'Search journals';

  @override
  String get journalsTitle => 'Journals';

  @override
  String get noJournalEntriesYet => 'No journal entries yet';

  @override
  String get noMatchingJournals => 'No matching journals';

  @override
  String get journalsEmptyBody =>
      'Write longer dated entries here. Use Notes for short scratchpad items.';

  @override
  String get addJournalEntryButton => 'Add journal entry';

  @override
  String get journalAboutMemberFieldLabel => 'About';

  @override
  String get journalAuthorFieldLabel => 'Written by';

  @override
  String get journalDateFieldLabel => 'Journal date';

  @override
  String get journalTimeFieldLabel => 'Journal time';

  @override
  String get journalAuthorNotRecorded => 'Not recorded';

  @override
  String journalWrittenBy(String name) {
    return 'Written by $name';
  }

  @override
  String get aboutMemberFilter => 'About a member';

  @override
  String get systemJournalLabel => 'System journal';

  @override
  String memberJournalLabel(String name) {
    return 'About $name';
  }

  @override
  String get untitledEntry => 'Untitled entry';

  @override
  String get emptyJournal => 'empty journal';

  @override
  String get deleteJournalEntryTooltip => 'Delete journal entry';

  @override
  String deleteJournalEntryFor(String title, String id) {
    return 'Delete journal entry $title ($id)';
  }

  @override
  String deleteJournalEntryForTitle(String title) {
    return 'Delete journal entry $title';
  }

  @override
  String get deleteJournalEntryTitle => 'Delete journal entry?';

  @override
  String get deleteJournalEntryBody =>
      'This entry will be permanently removed from this device.';

  @override
  String get editJournalEntryTitle => 'Edit journal entry';

  @override
  String get entryFieldLabel => 'Entry';

  @override
  String get saveEntryButton => 'Save entry';

  @override
  String get createEntryButton => 'Create entry';

  @override
  String get writeBeforeSaving => 'Write something before saving.';

  @override
  String get couldNotSaveDraft =>
      'Could not save. Your draft is still open; try again.';

  @override
  String get searchGroupsHint => 'Search groups';

  @override
  String get groupsTitle => 'Groups';

  @override
  String get noGroupsYet => 'No groups yet';

  @override
  String get noMatchingGroups => 'No matching groups';

  @override
  String get groupsEmptyBody => 'Add a group to organise members.';

  @override
  String get tryAnotherSearch => 'Try another search.';

  @override
  String get addGroupButton => 'Add group';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String groupSemanticLabel(String name, String members) {
    return '$name, $members';
  }

  @override
  String nestedGroupSemanticLabel(String name, int depth, String members) {
    return '$name, nested group level $depth, $members';
  }

  @override
  String groupAvatarSemanticLabel(String name) {
    return 'Avatar for group $name';
  }

  @override
  String get groupActionsTooltip => 'Group actions';

  @override
  String groupActionsFor(String name, String id) {
    return 'Group actions for $name ($id)';
  }

  @override
  String groupActionsForName(String name) {
    return 'Group actions for $name';
  }

  @override
  String get deleteGroupTitle => 'Delete group?';

  @override
  String get deleteGroupBody =>
      'Members stay saved. Child groups move up one level.';

  @override
  String get editButton => 'Edit';

  @override
  String get deleteButton => 'Delete';

  @override
  String get editGroupTitle => 'Edit group';

  @override
  String get nameFieldLabel => 'Name';

  @override
  String get emojiFieldLabel => 'Emoji';

  @override
  String get parentGroupFieldLabel => 'Parent group';

  @override
  String get noParentOption => 'No parent';

  @override
  String get colorHexFieldLabel => 'Colour hex';

  @override
  String get appearanceHexHint => '#RRGGBB';

  @override
  String get subsystemToggleTitle => 'Subgroup / subsystem';

  @override
  String get subsystemToggleBody =>
      'Subsystem members can overlap with the main group.';

  @override
  String get saveChangesButton => 'Save changes';

  @override
  String get saveGroupButton => 'Save group';

  @override
  String get invalidHexColorError => 'Use 6 hex digits, like #F2C75C.';

  @override
  String get purpleColorLabel => 'Purple';

  @override
  String get goldColorLabel => 'Gold';

  @override
  String get tealColorLabel => 'Teal';

  @override
  String get roseColorLabel => 'Rose';

  @override
  String get searchMessagesHint => 'Search messages';

  @override
  String get messagesTitle => 'Messages';

  @override
  String get noMessagesYet => 'No messages yet';

  @override
  String get noMatchingMessages => 'No matching messages';

  @override
  String get messagesEmptyBody => 'Leave local notes for the system here.';

  @override
  String get addMessageButton => 'Add message';

  @override
  String get systemMessageLabel => 'System message';

  @override
  String get unknownSenderLabel => 'Unknown sender';

  @override
  String get unknownMemberLabel => 'Unknown member';

  @override
  String messageMetadata(String sender, String date, String replyMarker) {
    return '$sender - $date$replyMarker';
  }

  @override
  String memberBoardMessageMetadata(
    String board,
    String sender,
    String date,
    String replyMarker,
  ) {
    return '$board board - $sender - $date$replyMarker';
  }

  @override
  String get messageReplyMarker => ' - reply';

  @override
  String get messageActionsTooltip => 'Message actions';

  @override
  String messageActionsFor(String sender, String id) {
    return 'Message actions for $sender ($id)';
  }

  @override
  String get messageEditedLabel => 'Edited';

  @override
  String get replyButton => 'Reply';

  @override
  String get deleteMessageTitle => 'Delete message?';

  @override
  String get deleteMessageBody =>
      'Move this message to Removed? You can restore or erase it there.';

  @override
  String get removedMessagesButton => 'Removed messages';

  @override
  String get activeMessagesButton => 'Back to messages';

  @override
  String get noRemovedMessages => 'No removed messages';

  @override
  String get removedMessagesEmptyBody =>
      'Messages you remove will appear here until you restore or erase them.';

  @override
  String get eraseMessageTitle => 'Erase message content?';

  @override
  String get eraseMessageBody =>
      'This erases the message text and its edit history from this device. An ID-only marker stays so replies keep their links. Existing backups may still contain the message.';

  @override
  String get eraseMessageButton => 'Erase content';

  @override
  String get editMessageTitle => 'Edit message';

  @override
  String get fromFieldLabel => 'From';

  @override
  String get boardFieldLabel => 'Board';

  @override
  String get systemBoardLabel => 'System board';

  @override
  String get memberBoardLabel => 'Member board';

  @override
  String get channelBoardLabel => 'Channel';

  @override
  String get channelFilter => 'Channel';

  @override
  String get categoryViewFieldLabel => 'View category';

  @override
  String get allCategoriesFilter => 'All categories';

  @override
  String get channelViewFieldLabel => 'View channel';

  @override
  String get allChannelsFilter => 'All channels';

  @override
  String channelBoardMessageMetadata(
    String channel,
    String sender,
    String date,
    String replyMarker,
  ) {
    return '$channel channel - $sender - $date$replyMarker';
  }

  @override
  String get manageChannelsButton => 'Manage channels';

  @override
  String get channelsTitle => 'Channels';

  @override
  String get categoriesTitle => 'Categories';

  @override
  String deleteChannelFor(String name, String id) {
    return 'Delete channel $name ($id)';
  }

  @override
  String deleteCategoryFor(String name, String id) {
    return 'Delete category $name ($id)';
  }

  @override
  String get addChannelButton => 'Add channel';

  @override
  String get addCategoryButton => 'Add category';

  @override
  String get editChannelTitle => 'Edit channel';

  @override
  String get editCategoryTitle => 'Edit category';

  @override
  String get channelNameFieldLabel => 'Channel name';

  @override
  String get categoryNameFieldLabel => 'Category name';

  @override
  String get categoryFieldLabel => 'Category';

  @override
  String get noCategoryLabel => 'No category';

  @override
  String get chooseChannelFirst => 'Choose a channel first.';

  @override
  String get deleteChannelTitle => 'Delete channel?';

  @override
  String get deleteChannelBody => 'Messages will remain on the system board.';

  @override
  String get deleteCategoryTitle => 'Delete category?';

  @override
  String get deleteCategoryBody => 'Its channels will remain uncategorised.';

  @override
  String replyingToMessage(String message) {
    return 'Replying to: $message';
  }

  @override
  String get messageFieldLabel => 'Message';

  @override
  String get saveMessageButton => 'Save message';

  @override
  String get chooseMemberBoardFirst => 'Choose a member board first.';

  @override
  String get offlineStatusPill => 'offline';

  @override
  String get localSystemName => 'Local system';

  @override
  String systemAvatarSemanticLabel(String systemName) {
    return 'System avatar for $systemName';
  }

  @override
  String systemMemberGroupCount(int memberCount, int groupCount) {
    String _temp0 = intl.Intl.pluralLogic(
      memberCount,
      locale: localeName,
      other: '$memberCount members',
      one: '1 member',
    );
    String _temp1 = intl.Intl.pluralLogic(
      groupCount,
      locale: localeName,
      other: '$groupCount groups',
      one: '1 group',
    );
    return '$_temp0 - $_temp1';
  }

  @override
  String get navigationDashboard => 'Dashboard';

  @override
  String get navigationMembers => 'Members';

  @override
  String get navigationFrontHistory => 'Front History';

  @override
  String get navigationCustomFronts => 'Custom fronts';

  @override
  String get navigationGroups => 'Groups';

  @override
  String get navigationNotes => 'Notes';

  @override
  String get navigationJournals => 'Journals';

  @override
  String get navigationAnalytics => 'Analytics';

  @override
  String get navigationChat => 'Chat';

  @override
  String get navigationPolls => 'Polls';

  @override
  String get navigationFriends => 'Friends';

  @override
  String get navigationUsefulLinks => 'Useful Links';

  @override
  String get navigationReminders => 'Reminders';

  @override
  String get navigationPrivacyBuckets => 'Privacy buckets';

  @override
  String get navigationTokens => 'Tokens';

  @override
  String get navigationUserReport => 'User Report';

  @override
  String get navigationNotificationHistory => 'Notification History';

  @override
  String get navigationHowTos => 'How-tos';

  @override
  String get navigationCustomFields => 'Custom Fields';

  @override
  String get navigationAccountSettings => 'Account Settings';

  @override
  String get navigationImportExport => 'Import / Export';

  @override
  String get navigationSync => 'Sync';

  @override
  String get navigationAppOptions => 'App options';

  @override
  String get navigationAbout => 'About';

  @override
  String get primaryNavigationHome => 'Home';

  @override
  String get primaryNavigationMembers => 'Members';

  @override
  String get primaryNavigationHistory => 'History';

  @override
  String get primaryNavigationInsights => 'Insights';

  @override
  String get frontingFilter => 'Fronting';

  @override
  String get archivedFilter => 'Archived';

  @override
  String get searchMembersHint => 'Search members';

  @override
  String get sortMembers => 'Sort members';

  @override
  String get savedMemberOrder => 'Saved order';

  @override
  String get memberNameOrder => 'Name A–Z';

  @override
  String get noMembersSavedLocally => 'No members saved locally';

  @override
  String get noMatchingMembers => 'No matching members';

  @override
  String get noMembersToRestore => 'No members to restore';

  @override
  String get removedMembersEmptyBody =>
      'Members you remove appear here until you restore or permanently delete them.';

  @override
  String get membersEmptyBody => 'Add a member or import your data.';

  @override
  String get addMemberButton => 'Add member';

  @override
  String get memberActionsTooltip => 'Member actions';

  @override
  String get deleteMemberTitle => 'Remove member?';

  @override
  String get removeMemberButton => 'Remove member';

  @override
  String removeMemberFailed(String error) {
    return 'Could not remove member: $error';
  }

  @override
  String get deletedFilter => 'Removed';

  @override
  String get deletedStatus => 'Removed';

  @override
  String get purgeMemberTitle => 'Erase member profile?';

  @override
  String purgeMemberBody(String name) {
    return 'Erase $name\'s name and profile from this device? Notes, messages and history keep their content and the member ID. Saved backups and retained import sources may still contain this profile. Delete those copies separately in Import / Export.';
  }

  @override
  String get purgeMemberButton => 'Erase profile';

  @override
  String deleteMemberBody(String name) {
    return 'Remove $name from active lists? Their current front will end. History, including votes, stays available and you can restore their profile from Removed.';
  }

  @override
  String memberArchived(String name) {
    return '$name moved to Archived.';
  }

  @override
  String memberRestored(String name) {
    return '$name restored to active members.';
  }

  @override
  String memberRestoredToArchive(String name) {
    return '$name restored to Archived. Restore them there to make them active.';
  }

  @override
  String get setFrontButton => 'Make current front';

  @override
  String get addToFrontButton => 'Add member to current front';

  @override
  String get addSelectedFrontButton => 'Add selected';

  @override
  String get setAsFrontButton => 'Make current front';

  @override
  String get replaceCurrentFrontButton => 'Replace current front';

  @override
  String get replaceCurrentFrontWarning =>
      'This ends other active member fronts. Continue?';

  @override
  String endMemberFrontButton(String name) {
    return 'End $name\'s front';
  }

  @override
  String get endMemberFrontWarning =>
      'This ends only this member\'s active front. Other members and custom fronts stay current. Continue?';

  @override
  String get activeCustomFrontsTitle => 'Active custom fronts';

  @override
  String endCustomFrontButton(String name) {
    return 'End $name\'s front';
  }

  @override
  String get endCustomFrontWarning =>
      'This ends only this custom front. Other active fronts stay current, and its history remains available. Continue?';

  @override
  String get endAllCurrentFrontsButton => 'End all current fronts';

  @override
  String get endAllCurrentFrontsWarning =>
      'This ends every active member and custom front. Their history remains available. Continue?';

  @override
  String get replaceCurrentMembersButton => 'Replace selected members';

  @override
  String get replaceSelectedFrontButton => 'Replace members';

  @override
  String get replaceCurrentMembersWarning =>
      'This ends active member fronts that are not selected. Active custom fronts stay current. Continue?';

  @override
  String memberActionsFor(String name, String id) {
    return 'Member actions for $name ($id)';
  }

  @override
  String memberActionsForName(String name) {
    return 'Member actions for $name';
  }

  @override
  String memberWithId(String name, String id) {
    return '$name ($id)';
  }

  @override
  String get frontActionPickerTooltip => 'Choose front action';

  @override
  String get noActionButton => 'No action';

  @override
  String get duplicateButton => 'Duplicate';

  @override
  String get restoreButton => 'Restore';

  @override
  String get archiveButton => 'Archive';

  @override
  String get noPronounsLabel => 'no pronouns';

  @override
  String get archivedStatus => 'archived';

  @override
  String get activeStatus => 'active';

  @override
  String get noDescriptionYet => 'No description yet.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get pronounsFieldLabel => 'Pronouns';

  @override
  String get birthdayFieldLabel => 'Birthday';

  @override
  String get privacyFieldLabel => 'Privacy';

  @override
  String get pluralKitIdFieldLabel => 'PluralKit ID';

  @override
  String get notLinkedLabel => 'not linked';

  @override
  String get avatarFieldLabel => 'Avatar';

  @override
  String get defaultLabel => 'default';

  @override
  String get tagsTitle => 'Tags';

  @override
  String get memberTagsTitle => 'Member tags';

  @override
  String get noneLabel => 'none';

  @override
  String get memberTagsDescription =>
      'Use tags for roles, statuses, subsystems, or any slices that do not need a full group.';

  @override
  String deleteTagTitle(String name) {
    return 'Delete tag $name?';
  }

  @override
  String get deleteTagBody => 'This removes the tag from every member.';

  @override
  String get noTagsYet => 'No tags yet.';

  @override
  String get newTagFieldLabel => 'New tag';

  @override
  String get tagColourFieldLabel => 'Tag colour';

  @override
  String get createTagButton => 'Create tag';

  @override
  String get saveTagsButton => 'Save tags';

  @override
  String get nameTagFirstError => 'Name the tag first.';

  @override
  String get dataTitle => 'Data';

  @override
  String get notSetLabel => 'not set';

  @override
  String get valueFieldLabel => 'Value';

  @override
  String get leaveBlankToClearHint => 'Leave blank to clear';

  @override
  String get saveValueButton => 'Save value';

  @override
  String get clearButton => 'Clear';

  @override
  String duplicateMemberName(String name) {
    return '$name copy';
  }

  @override
  String memberAvatarSemanticLabel(String name) {
    return 'Avatar for $name';
  }

  @override
  String get memberPreviewName => 'Preview';

  @override
  String get alterProfileTitle => 'Member profile';

  @override
  String get birthdayFieldHint => 'YYYY-MM-DD, MM-DD, or free text';

  @override
  String get privacyFieldHint => 'private, friends, public, or bucket name';

  @override
  String get avatarReferenceFieldLabel => 'Avatar URL or local ref';

  @override
  String get chooseImageButton => 'Choose image';

  @override
  String get primaryGroupFieldLabel => 'Primary group';

  @override
  String get noPrimaryGroupOption => 'No primary group';

  @override
  String get unknownGroupLabel => 'Unknown group (saved reference)';

  @override
  String get memberGroupsTitle => 'Member groups';

  @override
  String get groupMembersTitle => 'Members in this group';

  @override
  String get groupMembersHelp =>
      'Choose members here. Primary groups can be changed on each member\'s profile.';

  @override
  String get saveAlterButton => 'Save member';

  @override
  String get createAlterButton => 'Create member';

  @override
  String get openingImagePickerStatus => 'Opening image picker...';

  @override
  String get chooseMemberAvatarTitle => 'Choose member avatar';

  @override
  String get noImageSelectedStatus => 'No image selected.';

  @override
  String get selectedImageEmptyError => 'Selected image was empty.';

  @override
  String get selectedImageTooLargeError =>
      'Choose an image smaller than 10 MB.';

  @override
  String get selectedImageUnsupportedTypeError =>
      'Choose a PNG, JPEG, WebP, or GIF image.';

  @override
  String get avatarSavedStatus => 'Image selected. Save the profile to use it.';

  @override
  String get saveAvatarCopyButton => 'Save avatar copy';

  @override
  String get shareAvatarTemporarilyButton => 'Share temporarily';

  @override
  String get avatarExportUnavailable =>
      'This avatar is no longer available on this device.';

  @override
  String get avatarCopySaved => 'Avatar copy saved.';

  @override
  String couldNotSaveAvatar(Object error) {
    return 'Could not save avatar: $error';
  }

  @override
  String get avatarClearedStatus => 'Avatar cleared.';

  @override
  String get todayFilter => 'Today';

  @override
  String get weekFilter => 'Week';

  @override
  String get monthFilter => 'Month';

  @override
  String get searchFrontHistoryHint => 'Search front history';

  @override
  String get frontHistoryTitle => 'Front history';

  @override
  String get showFrontHistoryList => 'Show chronological list';

  @override
  String get showFrontHistoryCalendar => 'Show calendar';

  @override
  String get noFrontHistoryYet => 'No front history yet';

  @override
  String get frontHistoryEmptyBody =>
      'Set a front or import an archive to fill this in.';

  @override
  String get noMatchingFronts => 'No matching fronts';

  @override
  String get noMatchingFrontsBody =>
      'Try a wider date range or a shorter search.';

  @override
  String get addEntryButton => 'Add entry';

  @override
  String get resetButton => 'Reset';

  @override
  String get statusNoteFieldLabel => 'Status note';

  @override
  String get statusNoteFieldHint => 'Add context for this front';

  @override
  String get editEntryButton => 'Edit entry';

  @override
  String get deleteFrontEntryTitle => 'Delete front entry?';

  @override
  String get deleteFrontEntryBody =>
      'This removes this front history entry from the archive.';

  @override
  String get deleteEntryButton => 'Delete entry';

  @override
  String get addFrontHistoryTitle => 'Add front history';

  @override
  String get editFrontHistoryTitle => 'Edit front history';

  @override
  String get startedFieldLabel => 'Started';

  @override
  String get endedFieldLabel => 'Ended';

  @override
  String get customLabelFieldLabel => 'Custom label';

  @override
  String get customLabelFieldHelp => 'Used when no members are selected';

  @override
  String get endBeforeStartError => 'End time must be after the start time.';

  @override
  String get activeFrontFutureStartError =>
      'An active front cannot start in the future.';

  @override
  String get memberAlreadyFrontingError =>
      'A selected member already has an active front.';

  @override
  String get frontHistorySaveFailed =>
      'Could not save this front history entry. Try again.';

  @override
  String get chooseMembersOrLabelError =>
      'Choose members or enter a custom label.';

  @override
  String activeFrontTiming(String started) {
    return 'started $started - active';
  }

  @override
  String endedFrontTiming(String started, String ended) {
    return 'started $started - ended $ended';
  }

  @override
  String get customFieldsImportDescription =>
      'Supported imports can bring custom profile fields into the local archive.';

  @override
  String customFieldsWithValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fields have imported values.',
      one: '1 field has imported values.',
    );
    return '$_temp0';
  }

  @override
  String get noCustomFieldsYet => 'No custom fields yet';

  @override
  String get customFieldsEmptyBody =>
      'Add a field here, or import fields from a supported file.';

  @override
  String get addFieldButton => 'Add field';

  @override
  String valueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count values',
      one: '1 value',
    );
    return '$_temp0';
  }

  @override
  String get customFieldActionsTooltip => 'Custom field actions';

  @override
  String customFieldActionsFor(String name, String id) {
    return 'Custom field actions for $name ($id)';
  }

  @override
  String get deleteCustomFieldTitle => 'Delete custom field?';

  @override
  String deleteCustomFieldBody(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved values',
      one: '1 saved value',
    );
    return 'This removes “$name” and $_temp0 from this device.';
  }

  @override
  String customFieldValueSummary(String type, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count values',
      one: '1 value',
    );
    return '$type - $_temp0';
  }

  @override
  String get systemLabel => 'System';

  @override
  String get noMemberValuesYet => 'No member values yet';

  @override
  String get memberValuesEmptyBody =>
      'Set this field on a member profile to see its value here.';

  @override
  String get customFieldTitle => 'Custom field';

  @override
  String get editCustomFieldDescription =>
      'Edit the field definition. Existing values stay attached.';

  @override
  String get createCustomFieldDescription =>
      'Create a field that can hold member or system data.';

  @override
  String get typeFieldLabel => 'Type';

  @override
  String get textType => 'Text';

  @override
  String get longTextType => 'Long text';

  @override
  String get markdownType => 'Markdown';

  @override
  String get numberType => 'Number';

  @override
  String get dateType => 'Date';

  @override
  String get dateTimeType => 'Date and time';

  @override
  String get booleanType => 'Boolean';

  @override
  String get urlType => 'Link';

  @override
  String get colorType => 'Colour';

  @override
  String get selectType => 'Select';

  @override
  String get multiselectType => 'Multiple select';

  @override
  String get jsonType => 'Structured JSON';

  @override
  String get customFieldType => 'Custom / imported type';

  @override
  String get customFieldTypeIdLabel => 'Type ID';

  @override
  String get customFieldTypeIdHint => 'example.app.rating';

  @override
  String get customFieldTypeIdRequired => 'Enter a type ID.';

  @override
  String get customFieldChoicesLabel => 'Choices';

  @override
  String get customFieldChoicesHint => 'One choice per line';

  @override
  String get customFieldDateFormat => 'Use YYYY-MM-DD or choose a date.';

  @override
  String get customFieldInvalidDate => 'Enter a valid date as YYYY-MM-DD.';

  @override
  String get customFieldInvalidLink =>
      'Enter a link starting with https:// or http://.';

  @override
  String get chooseDateButton => 'Choose date';

  @override
  String get customFieldChoicesTooMany => 'Use no more than 100 choices.';

  @override
  String get customFieldChoiceTooLong =>
      'Keep each choice under 100 characters.';

  @override
  String get customFieldConfigurationLabel => 'Advanced configuration (JSON)';

  @override
  String get customFieldConfigurationHint =>
      'Optional object for app-specific settings';

  @override
  String get customFieldConfigurationObjectRequired =>
      'Configuration must be a JSON object.';

  @override
  String get customFieldConfigurationTooLarge =>
      'Keep configuration under 5,000 characters.';

  @override
  String get customFieldInvalidNumber => 'Enter a valid number.';

  @override
  String get customFieldInvalidJson => 'Enter valid JSON.';

  @override
  String get customFieldNoChoices =>
      'Add choices to this field definition first.';

  @override
  String get markdownImageBlockedLabel => 'Image not loaded automatically';

  @override
  String get privacyOptionsHint => 'private, friends, public';

  @override
  String get saveFieldButton => 'Save field';

  @override
  String get createFieldButton => 'Create field';

  @override
  String get searchCustomFrontsHint => 'Search custom fronts';

  @override
  String get customFrontsTitle => 'Custom fronts';

  @override
  String get customFrontsDescription =>
      'Statuses like Asleep, Away, or Lost time live here. They can front without becoming members.';

  @override
  String get addCustomFrontButton => 'Add custom front';

  @override
  String get noCustomFronts => 'No custom fronts';

  @override
  String get noMatches => 'No matches';

  @override
  String get customFrontsEmptyBody =>
      'Add one here, or import custom fronts from a supported file.';

  @override
  String get tryDifferentSearch => 'Try a different search.';

  @override
  String get namedCombinationsTitle => 'Named combinations';

  @override
  String get memberShortcutLabel => 'member shortcut';

  @override
  String get setNamedFrontTooltip => 'Set named front';

  @override
  String get deleteNamedFrontTooltip => 'Delete named front';

  @override
  String frontActionsFor(String name, String id) {
    return 'Front actions for $name ($id)';
  }

  @override
  String frontActionsForName(String name) {
    return 'Front actions for $name';
  }

  @override
  String frontActionFor(String action, String name, String id) {
    return '$action: $name ($id)';
  }

  @override
  String frontActionForName(String action, String name) {
    return '$action: $name';
  }

  @override
  String editFrontFor(String name, String id) {
    return 'Edit front $name ($id)';
  }

  @override
  String editFrontForName(String name) {
    return 'Edit front $name';
  }

  @override
  String deleteFrontFor(String name, String id) {
    return 'Delete front $name ($id)';
  }

  @override
  String deleteFrontForName(String name) {
    return 'Delete front $name';
  }

  @override
  String setFrontConfirmation(String name) {
    return 'Set $name as front';
  }

  @override
  String get deleteCustomFrontTitle => 'Delete custom front?';

  @override
  String get deleteNamedFrontTitle => 'Delete named front?';

  @override
  String get deleteSavedFrontBody =>
      'This removes the saved shortcut. Current fronts and history stay available. You can end an active custom front from the front picker.';

  @override
  String customFrontSemanticLabel(String name) {
    return 'Custom front $name';
  }

  @override
  String get customFrontLabel => 'custom front';

  @override
  String get setCustomFrontTooltip => 'Set custom front';

  @override
  String get editCustomFrontTooltip => 'Edit custom front';

  @override
  String get deleteCustomFrontTooltip => 'Delete custom front';

  @override
  String get editCustomFrontTitle => 'Edit custom front';

  @override
  String get customFrontEditorDescription =>
      'Custom fronts can be used from the front picker without changing member counts.';

  @override
  String get colourFieldLabel => 'Colour';

  @override
  String get importedAvatarReferenceFieldLabel =>
      'Avatar URL or imported local reference';

  @override
  String get createButton => 'Create';

  @override
  String get chooseCustomFrontAvatarTitle => 'Choose custom front avatar';

  @override
  String get localStatusLabel => 'local';

  @override
  String get offlineStatusLabel => 'offline';

  @override
  String get usefulLinksDescription =>
      'Quick places for importing, backing up, support, and project links.';

  @override
  String get inThisAppTitle => 'In this app';

  @override
  String get importFromSimplyPluralTitle => 'Import from Simply Plural';

  @override
  String get openImportSetupSubtitle => 'open import setup';

  @override
  String get backUpLocalDataTitle => 'Back up local data';

  @override
  String get exportDeviceArchiveSubtitle => 'export a device archive';

  @override
  String get customizeDashboardTitle => 'Customise dashboard';

  @override
  String get dashboardOptionsSubtitle => 'tiles, theme, and language';

  @override
  String get howToGuidesTitle => 'How-to guides';

  @override
  String get shortOfflineNotesSubtitle => 'short offline notes';

  @override
  String get projectTitle => 'Project';

  @override
  String get sourceTitle => 'Source';

  @override
  String get whatsNewTitle => 'What\'s new';

  @override
  String get apkReleasesTitle => 'APK releases';

  @override
  String get githubSponsorsTitle => 'GitHub Sponsors';

  @override
  String get patreonTitle => 'Patreon';

  @override
  String get howTosDescription =>
      'Short local notes for the flows people usually need first.';

  @override
  String get howToImportSimplyPluralStep1 =>
      'Export your Simply Plural data as JSON.';

  @override
  String get howToImportSimplyPluralStep2 =>
      'Open Import / Export and choose the file or paste JSON.';

  @override
  String get howToImportSimplyPluralStep3 =>
      'Review the preview, then apply it to the local archive.';

  @override
  String get howToImportSimplyPluralStep4 =>
      'Check members, groups, fronts, notes, and avatars after import.';

  @override
  String get openImportAction => 'Open import';

  @override
  String get trackFrontTitle => 'Track a front';

  @override
  String get howToTrackFrontStep1 => 'Open Dashboard or Front History.';

  @override
  String get howToTrackFrontStep2 =>
      'Use Make current front to pick members or a saved custom front.';

  @override
  String get howToTrackFrontStep3 =>
      'Use End all current fronts when nobody is fronting or the state ended.';

  @override
  String get howToTrackFrontStep4 => 'Front History keeps the local timeline.';

  @override
  String get openHistoryAction => 'Open history';

  @override
  String get saveCustomFrontsTitle => 'Save custom fronts';

  @override
  String get howToCustomFrontsStep1 => 'Open Custom fronts.';

  @override
  String get howToCustomFrontsStep2 =>
      'Add statuses like Asleep, Away, or blended front states.';

  @override
  String get howToCustomFrontsStep3 =>
      'Set them from the dashboard without creating extra members.';

  @override
  String get openCustomFrontsAction => 'Open custom fronts';

  @override
  String get backUpDeviceTitle => 'Back up this device';

  @override
  String get howToBackupStep1 => 'Open Import / Export.';

  @override
  String get howToBackupStep2 => 'Create a Pluris Haven archive.';

  @override
  String get howToBackupStep3 =>
      'Keep the file somewhere outside this phone too.';

  @override
  String get openExportAction => 'Open export';

  @override
  String get useCustomFieldsTitle => 'Use custom fields';

  @override
  String get howToCustomFieldsStep1 => 'Open Custom Fields.';

  @override
  String get howToCustomFieldsStep2 =>
      'Add a field like “age”, “role”, or “species”.';

  @override
  String get howToCustomFieldsStep3 =>
      'Set values per member from their profile.';

  @override
  String get howToCustomFieldsStep4 =>
      'Fields import from Simply Plural automatically.';

  @override
  String get openCustomFieldsAction => 'Open custom fields';

  @override
  String get setRemindersTitle => 'Set reminders';

  @override
  String get howToRemindersStep1 => 'Open Reminders.';

  @override
  String get howToRemindersStep2 =>
      'Pick a daily, weekly, or monthly schedule.';

  @override
  String get howToRemindersStep3 => 'Notifications will fire at the set time.';

  @override
  String get howToRemindersStep4 =>
      'Turn any reminder off without deleting it.';

  @override
  String get openRemindersAction => 'Open reminders';

  @override
  String get voteOnDecisionsTitle => 'Vote on system decisions';

  @override
  String get howToPollsStep1 => 'Open Polls and create a new poll.';

  @override
  String get howToPollsStep2 =>
      'Add options and choose single or multiple choice.';

  @override
  String get howToPollsStep3 =>
      'For votes by member, choose a member before voting.';

  @override
  String get howToPollsStep4 =>
      'Results stay on this device until you delete them.';

  @override
  String get openPollsAction => 'Open polls';

  @override
  String get importOtherAppsTitle => 'Import from other apps';

  @override
  String get howToOtherImportsStep1 =>
      'Export JSON from PluralKit, Tupperbox, or PluralSpace.';

  @override
  String get howToOtherImportsStep2 =>
      'Open Import / Export and upload the file.';

  @override
  String get howToOtherImportsStep3 =>
      'Select the matching service from the dropdown.';

  @override
  String get howToOtherImportsStep4 =>
      'Preview the records, then import into local storage.';

  @override
  String get useSubsystemsTitle => 'Use subsystems';

  @override
  String get howToSubsystemsStep1 => 'Open Groups and add or edit a group.';

  @override
  String get howToSubsystemsStep2 => 'Turn on “Subgroup / subsystem”.';

  @override
  String get howToSubsystemsStep3 =>
      'Members in subsystems can also be in the main group.';

  @override
  String get howToSubsystemsStep4 =>
      'The layers icon shows which groups are subsystems.';

  @override
  String get openGroupsAction => 'Open groups';

  @override
  String get analyticsTitle => 'Analytics';

  @override
  String get analyticsDescription => 'Fronting patterns from local history.';

  @override
  String get frontTimelineTitle => 'Front timeline';

  @override
  String frontTimelineRange(String start, String end) {
    return 'From $start to $end';
  }

  @override
  String get noAnalyticsTitle => 'No analytics yet';

  @override
  String get noAnalyticsBody =>
      'Make a front current or import front history to fill this in.';

  @override
  String get noAnalyticsInWindowTitle => 'No fronts in this period';

  @override
  String get noAnalyticsInWindowBody =>
      'Choose a longer period or All to see earlier front history.';

  @override
  String get totalFrontTimeLabel => 'Summed front time';

  @override
  String get summedFrontTimeExplanation =>
      'Overlapping front sessions are counted separately.';

  @override
  String get sessionsLabel => 'Sessions';

  @override
  String get averageLabel => 'Average';

  @override
  String get longestLabel => 'Longest';

  @override
  String get topFrontsTitle => 'Top fronts';

  @override
  String get hourOfDayTitle => 'Hour of day';

  @override
  String get hourOfDayExplanation =>
      'Time with anyone fronting, by local hour. Overlapping fronts count once here.';

  @override
  String get unknownLabel => 'Unknown';

  @override
  String get analyticsSevenDays => '7d';

  @override
  String get analyticsThirtyDays => '30d';

  @override
  String get analyticsOverview => 'Overview';

  @override
  String get analyticsTimeline => 'Timeline';

  @override
  String get analyticsHours => 'Hours';

  @override
  String get loadOlderFronts => 'Load older fronts';

  @override
  String frontHistoryShownCount(int shown, int loaded, int total) {
    return '$shown shown, $loaded loaded of $total total';
  }

  @override
  String get frontHistorySearchLimitedBody =>
      'No matches in the loaded history. Load older fronts to search more entries.';

  @override
  String get clearFrontHistoryFilters => 'Clear filters';

  @override
  String get analyticsNinetyDays => '90d';

  @override
  String get analyticsOneYear => '1y';

  @override
  String sessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String frontAnalyticsSemantic(String label, String duration, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$label, $duration, $_temp0';
  }

  @override
  String hourAnalyticsSemantic(int hour, String duration) {
    return '$hour:00, $duration';
  }

  @override
  String durationMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String durationHours(int hours) {
    return '${hours}h';
  }

  @override
  String durationDays(int days) {
    return '${days}d';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String durationDaysHours(int days, int hours) {
    return '${days}d ${hours}h';
  }

  @override
  String get noMembersYetTitle => 'No members yet';

  @override
  String get noMembersFrontPickerBody =>
      'Add members first, or set a custom front below.';

  @override
  String selectedMembersSummary(String names) {
    return 'Selected: $names';
  }

  @override
  String get noMatchingMembersTitle => 'No matching members';

  @override
  String get noMatchingMembersBody =>
      'Try a different name, pronoun, or PluralKit ID.';

  @override
  String get clearSelectionButton => 'Clear selection';

  @override
  String get setSelectedButton => 'Make selected member current front';

  @override
  String get setCofrontButton => 'Make selected members current front';

  @override
  String get saveSelectedNamedFrontButton => 'Save selected as named front';

  @override
  String get savedFrontsTitle => 'Saved fronts';

  @override
  String get searchSavedFrontsHint => 'Search saved fronts';

  @override
  String get noMatchingSavedFrontsTitle => 'No matching saved fronts';

  @override
  String get noMatchingSavedFrontsBody =>
      'Try another saved front name or status.';

  @override
  String get namedCombinationLabel => 'named combination';

  @override
  String get setSavedFrontTooltip => 'Set saved front';

  @override
  String get deleteSavedFrontTooltip => 'Delete saved front';

  @override
  String get labelFieldLabel => 'Label';

  @override
  String get setButtonLabel => 'Make current front';

  @override
  String get frontChangedTitle => 'Front changed';

  @override
  String get frontClearedTitle => 'Front cleared';

  @override
  String memberIsFronting(String name) {
    return '$name is fronting.';
  }

  @override
  String get noOneFrontingBody => 'No one is marked as fronting.';

  @override
  String get saveNamedFrontTitle => 'Save named front';

  @override
  String get frontingDefaultName => 'Fronting';

  @override
  String get cofrontDefaultName => 'Co-front';

  @override
  String savedNamedFront(String name) {
    return 'Saved “$name”';
  }

  @override
  String avatarForLabel(String name) {
    return 'Avatar for $name';
  }

  @override
  String get privacyBucketsDescription =>
      'Organise members into local groups. Buckets do not change the separate Privacy field on member profiles or share data.';

  @override
  String editPrivacyBucketNamed(String name) {
    return 'Edit privacy bucket $name';
  }

  @override
  String get noPrivacyBucketsTitle => 'No privacy buckets';

  @override
  String get noPrivacyBucketsBody =>
      'Create one to prepare member visibility rules.';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String bucketDescriptionMembers(String description, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$description - $_temp0';
  }

  @override
  String deleteNamedItem(String name) {
    return 'Delete $name';
  }

  @override
  String get deletePrivacyBucketTitle => 'Delete privacy bucket?';

  @override
  String deletePrivacyBucketBody(String name) {
    return 'Member assignments to $name will be removed.';
  }

  @override
  String get addBucketButton => 'Add bucket';

  @override
  String get relatedVisibilityTitle => 'Related visibility';

  @override
  String get memberVisibilityTitle => 'Member visibility';

  @override
  String get memberVisibilitySubtitle => 'edit privacy on member profiles';

  @override
  String get customFieldsPrivacyTitle => 'Custom fields privacy';

  @override
  String get customFieldsPrivacySubtitle => 'edit field-level labels';

  @override
  String get addPrivacyBucketTitle => 'Add privacy bucket';

  @override
  String get editPrivacyBucketTitle => 'Edit privacy bucket';

  @override
  String get membersTitle => 'Members';

  @override
  String get nameRequiredError => 'Name is required.';

  @override
  String get memberNameInvisibleControlsError =>
      'Remove invisible or directional control characters from the name.';

  @override
  String get memberNameDuplicateTitle => 'Member name already in use';

  @override
  String memberNameDuplicateBody(String name) {
    return 'A member named $name already exists. You can keep both; the app will show an ID where the names need distinguishing.';
  }

  @override
  String get saveDuplicateMemberButton => 'Save anyway';

  @override
  String get disabledStatusLabel => 'disabled';

  @override
  String get enabledStatusLabel => 'enabled';

  @override
  String get tokensDescription =>
      'Manage local API access. Import tokens are entered during the relevant import and are not stored here.';

  @override
  String get tokenStatusTitle => 'Token status';

  @override
  String get localTokenStoreTitle => 'Local token store';

  @override
  String get emptyStatusLabel => 'empty';

  @override
  String get localApiUnavailable =>
      'Local API controls are unavailable until this device\'s encrypted local archive is ready.';

  @override
  String get localApiDescription =>
      'The local API listens only on this device\'s loopback address. Create a separate, revocable client token for each integration.';

  @override
  String get localApiEnableTitle => 'Enable local API';

  @override
  String get localApiLoopbackOnly =>
      'Local device only. It is not exposed to your network.';

  @override
  String localApiListeningAt(String origin) {
    return 'Listening at $origin';
  }

  @override
  String localApiPortUnavailable(String origin) {
    return 'The saved address $origin is unavailable. Another app may be using its port.';
  }

  @override
  String get localApiStartFailed =>
      'The local API could not start on this device.';

  @override
  String get localApiClientsTitle => 'Local API clients';

  @override
  String get localApiCreateClient => 'Create client';

  @override
  String get localApiCreateClientSubtitle =>
      'Choose a name and only the data it needs';

  @override
  String get localApiClientName => 'Client name';

  @override
  String get localApiClientTokenTitle => 'Copy this client token now';

  @override
  String get localApiClientRevoked => 'revoked';

  @override
  String get localApiRevokeClient => 'Revoke client';

  @override
  String get pluralKitLiveImportTitle => 'PluralKit live import';

  @override
  String get pasteTokenDuringImportSubtitle => 'paste a token during import';

  @override
  String get syncTokensTitle => 'Sync tokens';

  @override
  String get requiresSyncSetupSubtitle => 'requires sync setup';

  @override
  String get userReportDescription =>
      'A small local snapshot you can copy before filing a bug. It excludes system and front names.';

  @override
  String get copyReportButton => 'Copy report';

  @override
  String get reportBugButton => 'Report a bug';

  @override
  String get relatedTitle => 'Related';

  @override
  String get importJobsTitle => 'Import jobs';

  @override
  String get importJobsSubtitle => 'open import details and errors';

  @override
  String get retainedImportPayloadsTitle => 'Retained import sources';

  @override
  String get retainedImportPayloadsDescription =>
      'These encrypted source collections are not used by the app. You can remove them without deleting mapped members, notes, or other imported records.';

  @override
  String retainedImportPayloadSummary(String source, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collections',
      one: '1 collection',
    );
    return '$source: $_temp0';
  }

  @override
  String get deleteRetainedImportPayloadsTooltip =>
      'Delete retained source collections';

  @override
  String get deleteRetainedImportPayloadsTitle =>
      'Delete retained source collections?';

  @override
  String deleteRetainedImportPayloadsDescription(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count encrypted source collections',
      one: '1 encrypted source collection',
    );
    return 'This permanently removes $_temp0. Mapped imported records stay in the app.';
  }

  @override
  String get retainedImportPayloadsDeleted =>
      'Retained source collections deleted';

  @override
  String get localEventLogSubtitle => 'local event log';

  @override
  String get localReportHeading => 'Pluris Haven local report';

  @override
  String get localReportStage => 'stage: pre-alpha';

  @override
  String localReportVersion(String version, String buildNumber) {
    return 'app version: $version (build $buildNumber)';
  }

  @override
  String localReportMembers(int count) {
    return 'members: $count';
  }

  @override
  String localReportGroups(int count) {
    return 'groups: $count';
  }

  @override
  String localReportNotes(int count) {
    return 'notes: $count';
  }

  @override
  String localReportFrontHistory(int count) {
    return 'front history: $count';
  }

  @override
  String get localReportStorage => 'storage: device';

  @override
  String get localReportSync => 'device sync: unavailable';

  @override
  String get reportCopiedMessage => 'Report copied';

  @override
  String get localSystemFallback => 'Local system';

  @override
  String systemAvatarFor(String name) {
    return 'System avatar for $name';
  }

  @override
  String get savedOnDeviceSubtitle => 'saved on device';

  @override
  String get editSystemProfileTooltip => 'Edit system profile';

  @override
  String get moveDataSubtitle => 'move data in or out';

  @override
  String get appOptionsSubtitle => 'theme, language, dashboard';

  @override
  String get offByDefaultSubtitle => 'availability and backups';

  @override
  String get deviceDatabaseSubtitle => 'device database';

  @override
  String get memberNameEncryptionTitle => 'Member name encryption';

  @override
  String get secureStorageKeySubtitle => 'key stored in device secure storage';

  @override
  String get destructiveActionsTitle => 'Destructive actions';

  @override
  String get confirmedWithDialogsSubtitle => 'confirmed with dialogs';

  @override
  String get systemProfileTitle => 'System profile';

  @override
  String get removeButton => 'Remove';

  @override
  String get systemNameFieldLabel => 'System name';

  @override
  String get savingStatus => 'Saving...';

  @override
  String get chooseSystemAvatarTitle => 'Choose system avatar';

  @override
  String couldNotSaveImage(String error) {
    return 'Could not save image: $error';
  }

  @override
  String plannedFeatureBody(String detail) {
    return '$detail\n\nThis part is not built yet. It is planned for a later pre-alpha build.';
  }

  @override
  String get okButtonLabel => 'OK';

  @override
  String statusSemanticLabel(String status) {
    return 'Status $status';
  }

  @override
  String get appName => 'Pluris Haven';

  @override
  String get importCompatibilityValue =>
      'Local archives and supported app imports';

  @override
  String get moneroTitle => 'Monero';

  @override
  String get noneTitle => 'None';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get appearanceSubtitle => 'colours, shape and text size';

  @override
  String get appearanceReset => 'Reset appearance overrides';

  @override
  String get backgroundColorLabel => 'Background colour';

  @override
  String get surfaceColorLabel => 'Surface colour';

  @override
  String get cardColorLabel => 'Card colour';

  @override
  String get textColorLabel => 'Text colour';

  @override
  String get mutedTextColorLabel => 'Muted text colour';

  @override
  String get outlineColorLabel => 'Outline colour';

  @override
  String get cornerRadiusLabel => 'Corner roundness';

  @override
  String get textScaleLabel => 'Text scale';

  @override
  String get spacingScaleLabel => 'Spacing scale';

  @override
  String get borderWidthLabel => 'Border weight';

  @override
  String get cardElevationLabel => 'Card elevation';

  @override
  String get saveAppearanceButton => 'Save appearance';

  @override
  String get appearanceContrastError =>
      'Text colours need more contrast against the background, surface and card colours.';

  @override
  String deleteFailed(String error) {
    return 'Could not remove this item: $error';
  }

  @override
  String systemCounts(int members, int groups) {
    String _temp0 = intl.Intl.pluralLogic(
      members,
      locale: localeName,
      other: '$members members',
      one: '1 member',
    );
    String _temp1 = intl.Intl.pluralLogic(
      groups,
      locale: localeName,
      other: '$groups groups',
      one: '1 group',
    );
    return '$_temp0 - $_temp1';
  }
}

/// The translations for English, as used in the United States (`en_US`).
class AppLocalizationsEnUs extends AppLocalizationsEn {
  AppLocalizationsEnUs() : super('en_US');

  @override
  String get customizeTitle => 'Customize';

  @override
  String get accentColorLabel => 'Accent color';

  @override
  String get openColorPickerTooltip => 'Open color picker';

  @override
  String get pickCustomColorButton => 'Pick a custom color';

  @override
  String get selectColorDialogTitle => 'Select color';

  @override
  String get applyColorButton => 'Use color';

  @override
  String get currentColorLabel => 'Current color';

  @override
  String get copyHexColorTooltip => 'Copy hex color';

  @override
  String get useCustomColorLabel => 'Use custom color';

  @override
  String get syncOffDescription =>
      'Device synchronization isn\'t available. Your data stays here. Use Import / Export to save an encrypted .phx.json archive.';

  @override
  String get openSourceLicencesLabel => 'Open-source licenses';

  @override
  String get importCancelledStatus => 'Import canceled.';

  @override
  String get importDedupePlurisHaven =>
      'local IDs, PluralKit IDs, normalized names';

  @override
  String get importDedupeSimplyPlural =>
      'Simply Plural IDs, PluralKit IDs, normalized names';

  @override
  String get importDedupePluralKitFile =>
      'PluralKit UUIDs, PluralKit short IDs, normalized names';

  @override
  String get importDedupeTupperbox => 'Tupperbox IDs, normalized names';

  @override
  String get importDedupePluralSpace => 'PluralSpace IDs, normalized names';

  @override
  String get importDedupeOpenPlural =>
      'OpenPlural IDs, source IDs, PluralKit IDs, normalized names';

  @override
  String get importDedupePluralPort =>
      'PluralPort IDs, source IDs, normalized names';

  @override
  String get importDedupePrism => 'Prism IDs, normalized names';

  @override
  String get importDedupeAmpersand => 'Ampersand UUIDs, normalized names';

  @override
  String get importReasonUnrecognised => 'could not recognize this file yet';

  @override
  String get importStageNormalize => 'normalize';

  @override
  String get importDiagnosticRecognizedRecords =>
      'Recognized records can be imported into the local archive.';

  @override
  String get importDiagnosticNoImportableRecords =>
      'No importable records were recognized.';

  @override
  String get saveCancelled => 'Save canceled.';

  @override
  String get groupsEmptyBody => 'Add a group to organize members.';

  @override
  String get colorHexFieldLabel => 'Color hex';

  @override
  String get deleteCategoryBody => 'Its channels will remain uncategorized.';

  @override
  String get tagColourFieldLabel => 'Tag color';

  @override
  String get colorType => 'Color';

  @override
  String get colourFieldLabel => 'Color';

  @override
  String get customizeDashboardTitle => 'Customize dashboard';

  @override
  String get privacyBucketsDescription =>
      'Organize members into local groups. Buckets do not change the separate Privacy field on member profiles or share data.';

  @override
  String get appearanceSubtitle => 'colors, shape and text size';

  @override
  String get backgroundColorLabel => 'Background color';

  @override
  String get surfaceColorLabel => 'Surface color';

  @override
  String get cardColorLabel => 'Card color';

  @override
  String get textColorLabel => 'Text color';

  @override
  String get mutedTextColorLabel => 'Muted text color';

  @override
  String get outlineColorLabel => 'Outline color';

  @override
  String get appearanceContrastError =>
      'Text colors need more contrast against the background, surface and card colors.';
}
