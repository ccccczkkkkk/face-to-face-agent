import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'Face Agent MVP'**
  String get appTitle;

  /// No description provided for @homeTitle.
  ///
  /// In zh, this message translates to:
  /// **'会话'**
  String get homeTitle;

  /// No description provided for @homeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有会话，点击右下角按钮新建一个吧。'**
  String get homeEmpty;

  /// No description provided for @sessionEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get sessionEdit;

  /// No description provided for @sessionDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get sessionDelete;

  /// No description provided for @sessionEditDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑会话'**
  String get sessionEditDialogTitle;

  /// No description provided for @sessionDeleteDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除会话'**
  String get sessionDeleteDialogTitle;

  /// No description provided for @sessionModeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'字幕模式'**
  String get sessionModeSubtitle;

  /// No description provided for @sessionModeLearning.
  ///
  /// In zh, this message translates to:
  /// **'学习模式'**
  String get sessionModeLearning;

  /// No description provided for @sessionModeImageLearning.
  ///
  /// In zh, this message translates to:
  /// **'图像学习'**
  String get sessionModeImageLearning;

  /// No description provided for @createModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择模式'**
  String get createModeTitle;

  /// No description provided for @createSubtitleDescription.
  ///
  /// In zh, this message translates to:
  /// **'实时转写、翻译、总结与对话辅助。'**
  String get createSubtitleDescription;

  /// No description provided for @createLearningDescription.
  ///
  /// In zh, this message translates to:
  /// **'实时字幕、连续选词、词典查询并保存语境解释。'**
  String get createLearningDescription;

  /// No description provided for @createImageLearningDescription.
  ///
  /// In zh, this message translates to:
  /// **'扫描照片、截图、小说或漫画，点按识别出的文字进行学习。'**
  String get createImageLearningDescription;

  /// No description provided for @imageLearningEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加第一张图片'**
  String get imageLearningEmptyTitle;

  /// No description provided for @imageLearningEmptyDescription.
  ///
  /// In zh, this message translates to:
  /// **'扫描页面或导入图片。文字识别会在设备本地执行，识别出的每一行都能使用现有的分词和解释工具。'**
  String get imageLearningEmptyDescription;

  /// No description provided for @imageLearningUnsupportedTitle.
  ///
  /// In zh, this message translates to:
  /// **'图像扫描暂不可用'**
  String get imageLearningUnsupportedTitle;

  /// No description provided for @imageLearningUnsupportedDescription.
  ///
  /// In zh, this message translates to:
  /// **'ML Kit 文档扫描目前仅支持 Android。'**
  String get imageLearningUnsupportedDescription;

  /// No description provided for @imageLearningStartScan.
  ///
  /// In zh, this message translates to:
  /// **'扫描或导入图片'**
  String get imageLearningStartScan;

  /// No description provided for @imageLearningAddPages.
  ///
  /// In zh, this message translates to:
  /// **'添加页面'**
  String get imageLearningAddPages;

  /// No description provided for @imageLearningImageMissing.
  ///
  /// In zh, this message translates to:
  /// **'此设备上没有保存该页面图片。'**
  String get imageLearningImageMissing;

  /// No description provided for @imageLearningScanFailed.
  ///
  /// In zh, this message translates to:
  /// **'图像识别失败：{reason}'**
  String imageLearningScanFailed(String reason);

  /// No description provided for @imageLearningPageCount.
  ///
  /// In zh, this message translates to:
  /// **'第 {current} / {total} 页'**
  String imageLearningPageCount(int current, int total);

  /// No description provided for @sessionDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定要删除“{title}”吗？'**
  String sessionDeleteConfirm(Object title);

  /// No description provided for @fieldTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get fieldTitle;

  /// No description provided for @actionCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get actionCancel;

  /// No description provided for @actionSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get actionSave;

  /// No description provided for @actionConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get actionConfirm;

  /// No description provided for @actionDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get actionDelete;

  /// No description provided for @languageAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get languageAuto;

  /// No description provided for @languageSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get languageSystem;

  /// No description provided for @languageChinese.
  ///
  /// In zh, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In zh, this message translates to:
  /// **'英文'**
  String get languageEnglish;

  /// No description provided for @languageJapanese.
  ///
  /// In zh, this message translates to:
  /// **'日文'**
  String get languageJapanese;

  /// No description provided for @languageKorean.
  ///
  /// In zh, this message translates to:
  /// **'韩文'**
  String get languageKorean;

  /// No description provided for @languageSource.
  ///
  /// In zh, this message translates to:
  /// **'原文'**
  String get languageSource;

  /// No description provided for @settingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// No description provided for @recordingSettings.
  ///
  /// In zh, this message translates to:
  /// **'录音设置'**
  String get recordingSettings;

  /// No description provided for @buttonStartRecording.
  ///
  /// In zh, this message translates to:
  /// **'开始录音'**
  String get buttonStartRecording;

  /// No description provided for @buttonStopRecording.
  ///
  /// In zh, this message translates to:
  /// **'停止录音'**
  String get buttonStopRecording;

  /// No description provided for @recordingModeMicrophone.
  ///
  /// In zh, this message translates to:
  /// **'麦克风'**
  String get recordingModeMicrophone;

  /// No description provided for @recordingModeSystemAudio.
  ///
  /// In zh, this message translates to:
  /// **'系统音频'**
  String get recordingModeSystemAudio;

  /// No description provided for @buttonStartFlutterMic.
  ///
  /// In zh, this message translates to:
  /// **'开始 Flutter 麦克风'**
  String get buttonStartFlutterMic;

  /// No description provided for @buttonStopFlutterMic.
  ///
  /// In zh, this message translates to:
  /// **'停止 Flutter 麦克风'**
  String get buttonStopFlutterMic;

  /// No description provided for @buttonStartSystemAudio.
  ///
  /// In zh, this message translates to:
  /// **'开始系统音频'**
  String get buttonStartSystemAudio;

  /// No description provided for @buttonStopSystemAudio.
  ///
  /// In zh, this message translates to:
  /// **'停止系统音频'**
  String get buttonStopSystemAudio;

  /// No description provided for @buttonStartNativeMic.
  ///
  /// In zh, this message translates to:
  /// **'开始原生麦克风'**
  String get buttonStartNativeMic;

  /// No description provided for @buttonStopNativeMic.
  ///
  /// In zh, this message translates to:
  /// **'停止原生麦克风'**
  String get buttonStopNativeMic;

  /// No description provided for @buttonConnectConfig.
  ///
  /// In zh, this message translates to:
  /// **'连接并发送配置'**
  String get buttonConnectConfig;

  /// No description provided for @buttonDisconnect.
  ///
  /// In zh, this message translates to:
  /// **'断开连接'**
  String get buttonDisconnect;

  /// No description provided for @buttonConnectShort.
  ///
  /// In zh, this message translates to:
  /// **'连接'**
  String get buttonConnectShort;

  /// No description provided for @labelTranscription.
  ///
  /// In zh, this message translates to:
  /// **'转写'**
  String get labelTranscription;

  /// No description provided for @labelTranslation.
  ///
  /// In zh, this message translates to:
  /// **'翻译'**
  String get labelTranslation;

  /// No description provided for @labelSummary.
  ///
  /// In zh, this message translates to:
  /// **'内容总结'**
  String get labelSummary;

  /// No description provided for @tooltipRequestSummary.
  ///
  /// In zh, this message translates to:
  /// **'总结新增转写'**
  String get tooltipRequestSummary;

  /// No description provided for @summaryGenerating.
  ///
  /// In zh, this message translates to:
  /// **'正在生成总结……'**
  String get summaryGenerating;

  /// No description provided for @summaryNoNewContent.
  ///
  /// In zh, this message translates to:
  /// **'还没有可总结的新增完整转写。'**
  String get summaryNoNewContent;

  /// No description provided for @summaryRequestFailed.
  ///
  /// In zh, this message translates to:
  /// **'总结失败，请重试；转写内容已保留。'**
  String get summaryRequestFailed;

  /// No description provided for @copyNotesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有可复制的笔记内容。'**
  String get copyNotesEmpty;

  /// No description provided for @copyNotesSuccess.
  ///
  /// In zh, this message translates to:
  /// **'笔记已复制到剪切板。'**
  String get copyNotesSuccess;

  /// No description provided for @tooltipCopyNotes.
  ///
  /// In zh, this message translates to:
  /// **'复制笔记'**
  String get tooltipCopyNotes;

  /// No description provided for @labelDebugLogs.
  ///
  /// In zh, this message translates to:
  /// **'调试日志'**
  String get labelDebugLogs;

  /// No description provided for @labelSideCaptionMode.
  ///
  /// In zh, this message translates to:
  /// **'侧边字幕模式'**
  String get labelSideCaptionMode;

  /// No description provided for @sideCaptionHint.
  ///
  /// In zh, this message translates to:
  /// **'你可以在这里查看转写、翻译和内容总结。'**
  String get sideCaptionHint;

  /// No description provided for @statusConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接 - {mode}'**
  String statusConnected(Object mode);

  /// No description provided for @statusReady.
  ///
  /// In zh, this message translates to:
  /// **'待命 - {mode}'**
  String statusReady(Object mode);

  /// No description provided for @statusRecording.
  ///
  /// In zh, this message translates to:
  /// **'录音中'**
  String get statusRecording;

  /// No description provided for @androidNotificationConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接 - {mode}'**
  String androidNotificationConnected(Object mode);

  /// No description provided for @androidNotificationRecording.
  ///
  /// In zh, this message translates to:
  /// **'录音中 - {mode}'**
  String androidNotificationRecording(Object mode);

  /// No description provided for @androidNotificationFinalizing.
  ///
  /// In zh, this message translates to:
  /// **'正在完成处理 - {mode}'**
  String androidNotificationFinalizing(Object mode);

  /// No description provided for @emptyPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'这里还没有内容。'**
  String get emptyPlaceholder;

  /// No description provided for @noLogsYet.
  ///
  /// In zh, this message translates to:
  /// **'还没有日志。'**
  String get noLogsYet;

  /// No description provided for @labelImportantEvents.
  ///
  /// In zh, this message translates to:
  /// **'重要事件'**
  String get labelImportantEvents;

  /// No description provided for @tooltipSubtitleContent.
  ///
  /// In zh, this message translates to:
  /// **'字幕内容'**
  String get tooltipSubtitleContent;

  /// No description provided for @tooltipImportantEvents.
  ///
  /// In zh, this message translates to:
  /// **'重要事件'**
  String get tooltipImportantEvents;

  /// No description provided for @microphonePermissionRequired.
  ///
  /// In zh, this message translates to:
  /// **'需要麦克风权限才能开始录音。'**
  String get microphonePermissionRequired;

  /// No description provided for @microphonePermissionOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'打开设置'**
  String get microphonePermissionOpenSettings;

  /// No description provided for @androidSystemAudioUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'Android 系统音频采集暂不可用，请先使用麦克风模式。'**
  String get androidSystemAudioUnavailable;

  /// No description provided for @labelConversationAssist.
  ///
  /// In zh, this message translates to:
  /// **'对话辅助'**
  String get labelConversationAssist;

  /// No description provided for @tooltipConversationAssist.
  ///
  /// In zh, this message translates to:
  /// **'对话辅助'**
  String get tooltipConversationAssist;

  /// No description provided for @conversationAssistEmpty.
  ///
  /// In zh, this message translates to:
  /// **'可以询问在当前对话语境中如何自然表达。'**
  String get conversationAssistEmpty;

  /// No description provided for @conversationAssistInputHint.
  ///
  /// In zh, this message translates to:
  /// **'你想表达什么？'**
  String get conversationAssistInputHint;

  /// No description provided for @conversationAssistSend.
  ///
  /// In zh, this message translates to:
  /// **'发送'**
  String get conversationAssistSend;

  /// No description provided for @conversationAssistWaiting.
  ///
  /// In zh, this message translates to:
  /// **'正在生成合适的表达……'**
  String get conversationAssistWaiting;

  /// No description provided for @conversationAssistConnectionFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法连接对话辅助服务。'**
  String get conversationAssistConnectionFailed;

  /// No description provided for @conversationAssistRequestFailed.
  ///
  /// In zh, this message translates to:
  /// **'对话辅助请求失败：{message}'**
  String conversationAssistRequestFailed(Object message);

  /// No description provided for @menuMore.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get menuMore;

  /// No description provided for @actionRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get actionRefresh;

  /// No description provided for @actionRefreshing.
  ///
  /// In zh, this message translates to:
  /// **'刷新中...'**
  String get actionRefreshing;

  /// No description provided for @settingsLanguage.
  ///
  /// In zh, this message translates to:
  /// **'界面语言'**
  String get settingsLanguage;

  /// No description provided for @darkMode.
  ///
  /// In zh, this message translates to:
  /// **'深色模式'**
  String get darkMode;

  /// No description provided for @featureComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'暂未开放'**
  String get featureComingSoon;

  /// No description provided for @refreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'刷新失败，本地会话仍然保留。'**
  String get refreshFailed;

  /// No description provided for @syncDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载会话失败：{reason}\n仍显示本地记录。'**
  String syncDownloadFailed(String reason);

  /// No description provided for @syncUploadFailed.
  ///
  /// In zh, this message translates to:
  /// **'上传会话失败：{reason}\n内容已保留在本地，稍后重试同步。'**
  String syncUploadFailed(String reason);

  /// No description provided for @localStorageFailed.
  ///
  /// In zh, this message translates to:
  /// **'本地保存或读取失败：{reason}'**
  String localStorageFailed(String reason);

  /// No description provided for @syncConflictRetry.
  ///
  /// In zh, this message translates to:
  /// **'服务端有更新的会话版本，本次上传未全部接收。本地内容仍保留且未标记为已同步，请刷新核对。'**
  String get syncConflictRetry;

  /// No description provided for @syncAddressMissing.
  ///
  /// In zh, this message translates to:
  /// **'未配置同步地址，请检查 .env 中的 SYNC_URL / WS_URL。'**
  String get syncAddressMissing;

  /// No description provided for @connectionAddressMissing.
  ///
  /// In zh, this message translates to:
  /// **'未配置服务器地址，请检查 .env 中的 WS_URL / WS_URLS。'**
  String get connectionAddressMissing;

  /// No description provided for @connectionFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接服务器失败：{reason}'**
  String connectionFailed(String reason);

  /// No description provided for @connectionLost.
  ///
  /// In zh, this message translates to:
  /// **'与服务器的连接已中断：{reason}'**
  String connectionLost(String reason);

  /// No description provided for @failureTimeout.
  ///
  /// In zh, this message translates to:
  /// **'连接超时，请检查网络或服务器是否在线。'**
  String get failureTimeout;

  /// No description provided for @failureInvalidResponse.
  ///
  /// In zh, this message translates to:
  /// **'服务器返回的内容格式不正确。'**
  String get failureInvalidResponse;

  /// No description provided for @failureNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络连接失败：{reason}'**
  String failureNetwork(String reason);

  /// No description provided for @failureSecureConnection.
  ///
  /// In zh, this message translates to:
  /// **'安全连接失败，请检查 HTTPS/WSS 证书和设备时间。'**
  String get failureSecureConnection;

  /// No description provided for @failureUnknown.
  ///
  /// In zh, this message translates to:
  /// **'服务器未提供具体原因。'**
  String get failureUnknown;

  /// No description provided for @finalizeTimedOut.
  ///
  /// In zh, this message translates to:
  /// **'等待服务端收尾超时。现有内容会保存到本地，未完成内容可稍后同步。'**
  String get finalizeTimedOut;

  /// No description provided for @finalizeFailed.
  ///
  /// In zh, this message translates to:
  /// **'服务端收尾失败：{reason}'**
  String finalizeFailed(String reason);

  /// No description provided for @learningDetailsTitle.
  ///
  /// In zh, this message translates to:
  /// **'词句详情'**
  String get learningDetailsTitle;

  /// No description provided for @learningEditTokenTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改转写'**
  String get learningEditTokenTitle;

  /// No description provided for @learningEditTokenHint.
  ///
  /// In zh, this message translates to:
  /// **'输入修正后的文字'**
  String get learningEditTokenHint;

  /// No description provided for @learningEditOffsetError.
  ///
  /// In zh, this message translates to:
  /// **'这个词的位置已与转写不一致，请重新打开详情后再试。'**
  String get learningEditOffsetError;

  /// No description provided for @learningHistoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'查词记录'**
  String get learningHistoryTitle;

  /// No description provided for @learningExplanationLanguage.
  ///
  /// In zh, this message translates to:
  /// **'解释语言'**
  String get learningExplanationLanguage;

  /// No description provided for @learningSelectHint.
  ///
  /// In zh, this message translates to:
  /// **'选择一个词或连续词组以查看解释。'**
  String get learningSelectHint;

  /// No description provided for @learningMeaning.
  ///
  /// In zh, this message translates to:
  /// **'含义'**
  String get learningMeaning;

  /// No description provided for @learningReading.
  ///
  /// In zh, this message translates to:
  /// **'读音'**
  String get learningReading;

  /// No description provided for @learningTranslation.
  ///
  /// In zh, this message translates to:
  /// **'翻译'**
  String get learningTranslation;

  /// No description provided for @learningPartOfSpeech.
  ///
  /// In zh, this message translates to:
  /// **'词性'**
  String get learningPartOfSpeech;

  /// No description provided for @learningBreakdown.
  ///
  /// In zh, this message translates to:
  /// **'词句拆解'**
  String get learningBreakdown;

  /// No description provided for @learningUsageHint.
  ///
  /// In zh, this message translates to:
  /// **'用法提示'**
  String get learningUsageHint;

  /// No description provided for @learningAskMore.
  ///
  /// In zh, this message translates to:
  /// **'补充解释'**
  String get learningAskMore;

  /// No description provided for @learningCommonUsage.
  ///
  /// In zh, this message translates to:
  /// **'当前词句的常见用法'**
  String get learningCommonUsage;

  /// No description provided for @learningEverydayAlternatives.
  ///
  /// In zh, this message translates to:
  /// **'更常见的日常同义表达'**
  String get learningEverydayAlternatives;

  /// No description provided for @learningContextGrammar.
  ///
  /// In zh, this message translates to:
  /// **'当前语境与语法说明'**
  String get learningContextGrammar;

  /// No description provided for @learningCustomQuestion.
  ///
  /// In zh, this message translates to:
  /// **'针对这个词句继续提问'**
  String get learningCustomQuestion;

  /// No description provided for @actionSend.
  ///
  /// In zh, this message translates to:
  /// **'发送'**
  String get actionSend;

  /// No description provided for @learningLookupFailed.
  ///
  /// In zh, this message translates to:
  /// **'查询失败：{reason}'**
  String learningLookupFailed(String reason);

  /// No description provided for @audioCaptureFailed.
  ///
  /// In zh, this message translates to:
  /// **'音频处理失败：{reason}'**
  String audioCaptureFailed(String reason);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
