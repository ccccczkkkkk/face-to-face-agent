// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Face Agent MVP';

  @override
  String get homeTitle => 'Sessions';

  @override
  String get homeEmpty =>
      'No sessions yet. Create one from the button in the bottom-right corner.';

  @override
  String get sessionEdit => 'Edit';

  @override
  String get sessionDelete => 'Delete';

  @override
  String get sessionEditDialogTitle => 'Edit Session';

  @override
  String get sessionDeleteDialogTitle => 'Delete Session';

  @override
  String get sessionModeSubtitle => 'Subtitle Mode';

  @override
  String get sessionModeLearning => 'Learning Mode';

  @override
  String get sessionModeImageLearning => 'Image Learning';

  @override
  String get createModeTitle => 'Choose a mode';

  @override
  String get createSubtitleDescription =>
      'Live transcription, translation, summaries, and conversation assistance.';

  @override
  String get createLearningDescription =>
      'Live subtitles with selectable words, dictionary lookup, and saved explanations.';

  @override
  String get createImageLearningDescription =>
      'Scan photos, screenshots, books, or comics and tap recognized text to study it.';

  @override
  String get imageLearningEmptyTitle => 'Add your first image';

  @override
  String get imageLearningEmptyDescription =>
      'Scan a page or import an image. Text recognition runs on this device, then each detected line can use the existing word and phrase tools.';

  @override
  String get imageLearningUnsupportedTitle => 'Image scanning is unavailable';

  @override
  String get imageLearningUnsupportedDescription =>
      'ML Kit document scanning is currently available on Android only.';

  @override
  String get imageLearningStartScan => 'Scan or import image';

  @override
  String get imageLearningAddPages => 'Add pages';

  @override
  String get imageLearningImageMissing =>
      'This page image is not available on this device.';

  @override
  String imageLearningScanFailed(String reason) {
    return 'Image recognition failed: $reason';
  }

  @override
  String imageLearningPageCount(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String sessionDeleteConfirm(Object title) {
    return 'Delete \"$title\"?';
  }

  @override
  String get fieldTitle => 'Title';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionSave => 'Save';

  @override
  String get actionConfirm => 'Confirm';

  @override
  String get actionDelete => 'Delete';

  @override
  String get languageAuto => 'Auto';

  @override
  String get languageSystem => 'Follow System';

  @override
  String get languageChinese => 'Chinese';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageJapanese => 'Japanese';

  @override
  String get languageKorean => 'Korean';

  @override
  String get languageSource => 'Source';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get recordingSettings => 'Recording Settings';

  @override
  String get buttonStartRecording => 'Start recording';

  @override
  String get buttonStopRecording => 'Stop recording';

  @override
  String get recordingModeMicrophone => 'Microphone';

  @override
  String get recordingModeSystemAudio => 'System Audio';

  @override
  String get buttonStartFlutterMic => 'Start Flutter Mic';

  @override
  String get buttonStopFlutterMic => 'Stop Flutter Mic';

  @override
  String get buttonStartSystemAudio => 'Start System Audio';

  @override
  String get buttonStopSystemAudio => 'Stop System Audio';

  @override
  String get buttonStartNativeMic => 'Start Native Mic';

  @override
  String get buttonStopNativeMic => 'Stop Native Mic';

  @override
  String get buttonConnectConfig => 'Connect and Send Config';

  @override
  String get buttonDisconnect => 'Disconnect';

  @override
  String get buttonConnectShort => 'Connect';

  @override
  String get labelTranscription => 'Transcription';

  @override
  String get labelTranslation => 'Translation';

  @override
  String get labelSummary => 'Summary';

  @override
  String get tooltipRequestSummary => 'Summarize new transcripts';

  @override
  String get summaryGenerating => 'Generating summary...';

  @override
  String get summaryNoNewContent =>
      'No new finalized transcripts to summarize.';

  @override
  String get summaryRequestFailed =>
      'Summary failed. Please try again; your transcripts are saved.';

  @override
  String get copyNotesEmpty => 'No notes are available to copy yet.';

  @override
  String get copyNotesSuccess => 'Notes copied to clipboard.';

  @override
  String get tooltipCopyNotes => 'Copy notes';

  @override
  String get labelDebugLogs => 'Debug Logs';

  @override
  String get labelSideCaptionMode => 'Sidebar Subtitle Mode';

  @override
  String get sideCaptionHint =>
      'You can review transcription, translation, and summaries here.';

  @override
  String statusConnected(Object mode) {
    return 'Connected - $mode';
  }

  @override
  String statusReady(Object mode) {
    return 'Ready - $mode';
  }

  @override
  String get statusRecording => 'Recording';

  @override
  String androidNotificationConnected(Object mode) {
    return 'Connected - $mode';
  }

  @override
  String androidNotificationRecording(Object mode) {
    return 'Recording - $mode';
  }

  @override
  String androidNotificationFinalizing(Object mode) {
    return 'Finishing - $mode';
  }

  @override
  String get emptyPlaceholder => 'Nothing here yet.';

  @override
  String get noLogsYet => 'No logs yet.';

  @override
  String get labelImportantEvents => 'Important Events';

  @override
  String get tooltipSubtitleContent => 'Subtitle content';

  @override
  String get tooltipImportantEvents => 'Important events';

  @override
  String get microphonePermissionRequired =>
      'Microphone permission is required to start recording.';

  @override
  String get microphonePermissionOpenSettings => 'Open Settings';

  @override
  String get androidSystemAudioUnavailable =>
      'Android system audio capture is not available yet. Please use microphone mode for now.';

  @override
  String get labelConversationAssist => 'Conversation Assist';

  @override
  String get tooltipConversationAssist => 'Conversation assist';

  @override
  String get conversationAssistEmpty =>
      'Ask how to express something naturally in the current conversation.';

  @override
  String get conversationAssistInputHint => 'What would you like to say?';

  @override
  String get conversationAssistSend => 'Send';

  @override
  String get conversationAssistWaiting => 'Preparing an expression...';

  @override
  String get conversationAssistConnectionFailed =>
      'Could not connect to the conversation assist service.';

  @override
  String conversationAssistRequestFailed(Object message) {
    return 'Conversation assist failed: $message';
  }

  @override
  String get menuMore => 'More options';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get actionRefreshing => 'Refreshing...';

  @override
  String get settingsLanguage => 'App language';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get featureComingSoon => 'Coming soon';

  @override
  String get refreshFailed =>
      'Unable to refresh. Your local sessions are still available.';

  @override
  String syncDownloadFailed(String reason) {
    return 'Session download failed: $reason\nShowing your local sessions.';
  }

  @override
  String syncUploadFailed(String reason) {
    return 'Session upload failed: $reason\nYour content is kept locally. Retry sync later.';
  }

  @override
  String localStorageFailed(String reason) {
    return 'Local save or read failed: $reason';
  }

  @override
  String get syncConflictRetry =>
      'The server has newer sessions and did not accept the entire upload. Local content is retained and not marked synced. Refresh to review.';

  @override
  String get syncAddressMissing =>
      'No sync address configured. Check SYNC_URL / WS_URL in .env.';

  @override
  String get connectionAddressMissing =>
      'No server address configured. Check WS_URL / WS_URLS in .env.';

  @override
  String connectionFailed(String reason) {
    return 'Server connection failed: $reason';
  }

  @override
  String connectionLost(String reason) {
    return 'The server connection was interrupted: $reason';
  }

  @override
  String get failureTimeout =>
      'Connection timed out. Check your network and whether the server is online.';

  @override
  String get failureInvalidResponse =>
      'The server returned an invalid response format.';

  @override
  String failureNetwork(String reason) {
    return 'Network connection failed: $reason';
  }

  @override
  String get failureSecureConnection =>
      'Secure connection failed. Check the HTTPS/WSS certificate and your device clock.';

  @override
  String get failureUnknown => 'No specific reason was provided by the server.';

  @override
  String get finalizeTimedOut =>
      'Server finalization timed out. Current content will be saved locally; unfinished content can be synced later.';

  @override
  String finalizeFailed(String reason) {
    return 'Server finalization failed: $reason';
  }

  @override
  String get learningDetailsTitle => 'Word and Phrase Details';

  @override
  String get learningEditTokenTitle => 'Edit transcription';

  @override
  String get learningEditTokenHint => 'Enter the corrected text';

  @override
  String get learningEditOffsetError =>
      'This token no longer matches the transcript. Reopen the details and try again.';

  @override
  String get learningHistoryTitle => 'Lookup history';

  @override
  String get learningExplanationLanguage => 'Explanation language';

  @override
  String get learningSelectHint =>
      'Select a word or a continuous phrase to view its explanation.';

  @override
  String get learningMeaning => 'Meaning';

  @override
  String get learningReading => 'Reading';

  @override
  String get learningTranslation => 'Translation';

  @override
  String get learningPartOfSpeech => 'Part of speech';

  @override
  String get learningBreakdown => 'Breakdown';

  @override
  String get learningUsageHint => 'Usage';

  @override
  String get learningAskMore => 'Ask for more detail';

  @override
  String get learningCommonUsage => 'Common usage';

  @override
  String get learningEverydayAlternatives => 'Everyday alternatives';

  @override
  String get learningContextGrammar => 'Context and grammar';

  @override
  String get learningCustomQuestion => 'Ask a question about this expression';

  @override
  String get actionSend => 'Send';

  @override
  String learningLookupFailed(String reason) {
    return 'Lookup failed: $reason';
  }

  @override
  String audioCaptureFailed(String reason) {
    return 'Audio processing failed: $reason';
  }
}
