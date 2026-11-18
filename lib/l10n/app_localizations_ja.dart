// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Face Agent MVP';

  @override
  String get homeTitle => '会話';

  @override
  String get homeEmpty => 'まだ会話はありません。右下のボタンから新しく作成できます。';

  @override
  String get sessionEdit => '編集';

  @override
  String get sessionDelete => '削除';

  @override
  String get sessionEditDialogTitle => '会話を編集';

  @override
  String get sessionDeleteDialogTitle => '会話を削除';

  @override
  String get sessionModeSubtitle => '字幕モード';

  @override
  String get sessionModeLearning => '学習モード';

  @override
  String get sessionModeImageLearning => '画像学習';

  @override
  String get createModeTitle => 'モードを選択';

  @override
  String get createSubtitleDescription => 'リアルタイム文字起こし、翻訳、要約、会話支援を利用します。';

  @override
  String get createLearningDescription => '字幕から単語や連続した語句を選び、辞書検索と説明を保存します。';

  @override
  String get createImageLearningDescription =>
      '写真、スクリーンショット、小説、漫画を読み取り、認識した文字をタップして学習します。';

  @override
  String get imageLearningEmptyTitle => '最初の画像を追加';

  @override
  String get imageLearningEmptyDescription =>
      'ページをスキャンするか画像を読み込みます。文字認識は端末上で行われ、検出した各行で既存の単語・フレーズ学習機能を利用できます。';

  @override
  String get imageLearningUnsupportedTitle => '画像スキャンを利用できません';

  @override
  String get imageLearningUnsupportedDescription =>
      'ML Kit のドキュメントスキャンは現在 Android のみ対応しています。';

  @override
  String get imageLearningStartScan => 'スキャンまたは画像を読み込む';

  @override
  String get imageLearningAddPages => 'ページを追加';

  @override
  String get imageLearningImageMissing => 'この端末にページ画像が保存されていません。';

  @override
  String imageLearningScanFailed(String reason) {
    return '画像認識に失敗しました：$reason';
  }

  @override
  String imageLearningPageCount(int current, int total) {
    return '$current / $total ページ';
  }

  @override
  String sessionDeleteConfirm(Object title) {
    return '「$title」を削除しますか？';
  }

  @override
  String get fieldTitle => 'タイトル';

  @override
  String get actionCancel => 'キャンセル';

  @override
  String get actionSave => '保存';

  @override
  String get actionConfirm => '確認';

  @override
  String get actionDelete => '削除';

  @override
  String get languageAuto => '自動';

  @override
  String get languageSystem => 'システムに従う';

  @override
  String get languageChinese => '中国語';

  @override
  String get languageEnglish => '英語';

  @override
  String get languageJapanese => '日本語';

  @override
  String get languageKorean => '韓国語';

  @override
  String get languageSource => '原文';

  @override
  String get settingsTitle => '設定';

  @override
  String get recordingSettings => '録音設定';

  @override
  String get buttonStartRecording => '録音を開始';

  @override
  String get buttonStopRecording => '録音を停止';

  @override
  String get recordingModeMicrophone => 'マイク';

  @override
  String get recordingModeSystemAudio => 'システム音声';

  @override
  String get buttonStartFlutterMic => 'Flutter マイクを開始';

  @override
  String get buttonStopFlutterMic => 'Flutter マイクを停止';

  @override
  String get buttonStartSystemAudio => 'システム音声を開始';

  @override
  String get buttonStopSystemAudio => 'システム音声を停止';

  @override
  String get buttonStartNativeMic => 'ネイティブマイクを開始';

  @override
  String get buttonStopNativeMic => 'ネイティブマイクを停止';

  @override
  String get buttonConnectConfig => '接続して設定を送信';

  @override
  String get buttonDisconnect => '切断';

  @override
  String get buttonConnectShort => '接続';

  @override
  String get labelTranscription => '文字起こし';

  @override
  String get labelTranslation => '翻訳';

  @override
  String get labelSummary => '内容まとめ';

  @override
  String get tooltipRequestSummary => '新しい文字起こしをまとめる';

  @override
  String get summaryGenerating => 'まとめを作成しています…';

  @override
  String get summaryNoNewContent => 'まとめる新しい確定済みの文字起こしはありません。';

  @override
  String get summaryRequestFailed =>
      'まとめの作成に失敗しました。文字起こしは保存されています。もう一度お試しください。';

  @override
  String get copyNotesEmpty => 'コピーできるノートはまだありません。';

  @override
  String get copyNotesSuccess => 'ノートをクリップボードにコピーしました。';

  @override
  String get tooltipCopyNotes => 'ノートをコピー';

  @override
  String get labelDebugLogs => 'デバッグログ';

  @override
  String get labelSideCaptionMode => 'サイド字幕モード';

  @override
  String get sideCaptionHint => 'ここで文字起こし、翻訳、内容まとめを確認できます。';

  @override
  String statusConnected(Object mode) {
    return '接続中 - $mode';
  }

  @override
  String statusReady(Object mode) {
    return '待機中 - $mode';
  }

  @override
  String get statusRecording => '録音中';

  @override
  String androidNotificationConnected(Object mode) {
    return '接続中 - $mode';
  }

  @override
  String androidNotificationRecording(Object mode) {
    return '録音中 - $mode';
  }

  @override
  String androidNotificationFinalizing(Object mode) {
    return '処理を完了中 - $mode';
  }

  @override
  String get emptyPlaceholder => 'まだ内容はありません。';

  @override
  String get noLogsYet => 'まだログはありません。';

  @override
  String get labelImportantEvents => '重要な出来事';

  @override
  String get tooltipSubtitleContent => '字幕内容';

  @override
  String get tooltipImportantEvents => '重要な出来事';

  @override
  String get microphonePermissionRequired => '録音を開始するにはマイク権限が必要です。';

  @override
  String get microphonePermissionOpenSettings => '設定を開く';

  @override
  String get androidSystemAudioUnavailable =>
      'Android のシステム音声取得はまだ利用できません。今はマイクモードを使用してください。';

  @override
  String get labelConversationAssist => '会話アシスト';

  @override
  String get tooltipConversationAssist => '会話アシスト';

  @override
  String get conversationAssistEmpty => '現在の会話に合う自然な表現を質問できます。';

  @override
  String get conversationAssistInputHint => '何を伝えたいですか？';

  @override
  String get conversationAssistSend => '送信';

  @override
  String get conversationAssistWaiting => '適切な表現を作成しています…';

  @override
  String get conversationAssistConnectionFailed => '会話アシストサービスに接続できませんでした。';

  @override
  String conversationAssistRequestFailed(Object message) {
    return '会話アシストに失敗しました：$message';
  }

  @override
  String get menuMore => 'その他の操作';

  @override
  String get actionRefresh => '更新';

  @override
  String get actionRefreshing => '更新中...';

  @override
  String get settingsLanguage => '表示言語';

  @override
  String get darkMode => 'ダークモード';

  @override
  String get featureComingSoon => '準備中';

  @override
  String get refreshFailed => '更新できませんでした。ローカルの履歴は引き続き利用できます。';

  @override
  String syncDownloadFailed(String reason) {
    return '履歴のダウンロードに失敗しました：$reason\nローカルの履歴を引き続き表示します。';
  }

  @override
  String syncUploadFailed(String reason) {
    return '履歴のアップロードに失敗しました：$reason\n内容はローカルに保存されています。後で同期を再試行してください。';
  }

  @override
  String localStorageFailed(String reason) {
    return 'ローカルの保存または読み込みに失敗しました：$reason';
  }

  @override
  String get syncConflictRetry =>
      'サーバーに新しい履歴があるため、アップロードの一部が受理されませんでした。ローカルの内容は保持され、同期済みにはしていません。更新して確認してください。';

  @override
  String get syncAddressMissing =>
      '同期先が未設定です。.env の SYNC_URL / WS_URL を確認してください。';

  @override
  String get connectionAddressMissing =>
      'サーバーが未設定です。.env の WS_URL / WS_URLS を確認してください。';

  @override
  String connectionFailed(String reason) {
    return 'サーバーへの接続に失敗しました：$reason';
  }

  @override
  String connectionLost(String reason) {
    return 'サーバーとの接続が切れました：$reason';
  }

  @override
  String get failureTimeout => '接続がタイムアウトしました。ネットワークとサーバーを確認してください。';

  @override
  String get failureInvalidResponse => 'サーバーの応答形式が正しくありません。';

  @override
  String failureNetwork(String reason) {
    return 'ネットワーク接続に失敗しました：$reason';
  }

  @override
  String get failureSecureConnection =>
      '安全な接続に失敗しました。HTTPS/WSS 証明書と端末の時刻を確認してください。';

  @override
  String get failureUnknown => 'サーバーから具体的な理由が提供されていません。';

  @override
  String get finalizeTimedOut =>
      'サーバーの終了処理がタイムアウトしました。現在の内容はローカルに保存され、未完了の内容は後で同期できます。';

  @override
  String finalizeFailed(String reason) {
    return 'サーバーの終了処理に失敗しました：$reason';
  }

  @override
  String get learningDetailsTitle => '単語・フレーズの詳細';

  @override
  String get learningEditTokenTitle => '転写を修正';

  @override
  String get learningEditTokenHint => '修正後のテキストを入力';

  @override
  String get learningEditOffsetError => 'この単語の位置が転写と一致しません。詳細を開き直して再試行してください。';

  @override
  String get learningHistoryTitle => '単語検索履歴';

  @override
  String get learningExplanationLanguage => '説明の言語';

  @override
  String get learningSelectHint => '単語または連続したフレーズを選択すると説明が表示されます。';

  @override
  String get learningMeaning => '意味';

  @override
  String get learningReading => '読み方';

  @override
  String get learningTranslation => '翻訳';

  @override
  String get learningPartOfSpeech => '品詞';

  @override
  String get learningBreakdown => '構成';

  @override
  String get learningUsageHint => '使い方';

  @override
  String get learningAskMore => '追加説明';

  @override
  String get learningCommonUsage => 'よくある使い方';

  @override
  String get learningEverydayAlternatives => '日常でよく使う類義表現';

  @override
  String get learningContextGrammar => '文脈と文法の説明';

  @override
  String get learningCustomQuestion => 'この表現について質問する';

  @override
  String get actionSend => '送信';

  @override
  String learningLookupFailed(String reason) {
    return '検索に失敗しました：$reason';
  }

  @override
  String audioCaptureFailed(String reason) {
    return '音声処理に失敗しました：$reason';
  }
}
