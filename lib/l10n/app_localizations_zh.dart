// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Face Agent MVP';

  @override
  String get homeTitle => '会话';

  @override
  String get homeEmpty => '还没有会话，点击右下角按钮新建一个吧。';

  @override
  String get sessionEdit => '编辑';

  @override
  String get sessionDelete => '删除';

  @override
  String get sessionEditDialogTitle => '编辑会话';

  @override
  String get sessionDeleteDialogTitle => '删除会话';

  @override
  String get sessionModeSubtitle => '字幕模式';

  @override
  String get sessionModeLearning => '学习模式';

  @override
  String get sessionModeImageLearning => '图像学习';

  @override
  String get createModeTitle => '选择模式';

  @override
  String get createSubtitleDescription => '实时转写、翻译、总结与对话辅助。';

  @override
  String get createLearningDescription => '实时字幕、连续选词、词典查询并保存语境解释。';

  @override
  String get createImageLearningDescription => '扫描照片、截图、小说或漫画，点按识别出的文字进行学习。';

  @override
  String get imageLearningEmptyTitle => '添加第一张图片';

  @override
  String get imageLearningEmptyDescription =>
      '扫描页面或导入图片。文字识别会在设备本地执行，识别出的每一行都能使用现有的分词和解释工具。';

  @override
  String get imageLearningUnsupportedTitle => '图像扫描暂不可用';

  @override
  String get imageLearningUnsupportedDescription => 'ML Kit 文档扫描目前仅支持 Android。';

  @override
  String get imageLearningStartScan => '扫描或导入图片';

  @override
  String get imageLearningAddPages => '添加页面';

  @override
  String get imageLearningImageMissing => '此设备上没有保存该页面图片。';

  @override
  String imageLearningScanFailed(String reason) {
    return '图像识别失败：$reason';
  }

  @override
  String imageLearningPageCount(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String sessionDeleteConfirm(Object title) {
    return '确定要删除“$title”吗？';
  }

  @override
  String get fieldTitle => '标题';

  @override
  String get actionCancel => '取消';

  @override
  String get actionSave => '保存';

  @override
  String get actionConfirm => '确认';

  @override
  String get actionDelete => '删除';

  @override
  String get languageAuto => '自动';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => '英文';

  @override
  String get languageJapanese => '日文';

  @override
  String get languageKorean => '韩文';

  @override
  String get languageSource => '原文';

  @override
  String get settingsTitle => '设置';

  @override
  String get recordingSettings => '录音设置';

  @override
  String get buttonStartRecording => '开始录音';

  @override
  String get buttonStopRecording => '停止录音';

  @override
  String get recordingModeMicrophone => '麦克风';

  @override
  String get recordingModeSystemAudio => '系统音频';

  @override
  String get buttonStartFlutterMic => '开始 Flutter 麦克风';

  @override
  String get buttonStopFlutterMic => '停止 Flutter 麦克风';

  @override
  String get buttonStartSystemAudio => '开始系统音频';

  @override
  String get buttonStopSystemAudio => '停止系统音频';

  @override
  String get buttonStartNativeMic => '开始原生麦克风';

  @override
  String get buttonStopNativeMic => '停止原生麦克风';

  @override
  String get buttonConnectConfig => '连接并发送配置';

  @override
  String get buttonDisconnect => '断开连接';

  @override
  String get buttonConnectShort => '连接';

  @override
  String get labelTranscription => '转写';

  @override
  String get labelTranslation => '翻译';

  @override
  String get labelSummary => '内容总结';

  @override
  String get tooltipRequestSummary => '总结新增转写';

  @override
  String get summaryGenerating => '正在生成总结……';

  @override
  String get summaryNoNewContent => '还没有可总结的新增完整转写。';

  @override
  String get summaryRequestFailed => '总结失败，请重试；转写内容已保留。';

  @override
  String get copyNotesEmpty => '还没有可复制的笔记内容。';

  @override
  String get copyNotesSuccess => '笔记已复制到剪切板。';

  @override
  String get tooltipCopyNotes => '复制笔记';

  @override
  String get labelDebugLogs => '调试日志';

  @override
  String get labelSideCaptionMode => '侧边字幕模式';

  @override
  String get sideCaptionHint => '你可以在这里查看转写、翻译和内容总结。';

  @override
  String statusConnected(Object mode) {
    return '已连接 - $mode';
  }

  @override
  String statusReady(Object mode) {
    return '待命 - $mode';
  }

  @override
  String get statusRecording => '录音中';

  @override
  String androidNotificationConnected(Object mode) {
    return '已连接 - $mode';
  }

  @override
  String androidNotificationRecording(Object mode) {
    return '录音中 - $mode';
  }

  @override
  String androidNotificationFinalizing(Object mode) {
    return '正在完成处理 - $mode';
  }

  @override
  String get emptyPlaceholder => '这里还没有内容。';

  @override
  String get noLogsYet => '还没有日志。';

  @override
  String get labelImportantEvents => '重要事件';

  @override
  String get tooltipSubtitleContent => '字幕内容';

  @override
  String get tooltipImportantEvents => '重要事件';

  @override
  String get microphonePermissionRequired => '需要麦克风权限才能开始录音。';

  @override
  String get microphonePermissionOpenSettings => '打开设置';

  @override
  String get androidSystemAudioUnavailable => 'Android 系统音频采集暂不可用，请先使用麦克风模式。';

  @override
  String get labelConversationAssist => '对话辅助';

  @override
  String get tooltipConversationAssist => '对话辅助';

  @override
  String get conversationAssistEmpty => '可以询问在当前对话语境中如何自然表达。';

  @override
  String get conversationAssistInputHint => '你想表达什么？';

  @override
  String get conversationAssistSend => '发送';

  @override
  String get conversationAssistWaiting => '正在生成合适的表达……';

  @override
  String get conversationAssistConnectionFailed => '无法连接对话辅助服务。';

  @override
  String conversationAssistRequestFailed(Object message) {
    return '对话辅助请求失败：$message';
  }

  @override
  String get menuMore => '更多操作';

  @override
  String get actionRefresh => '刷新';

  @override
  String get actionRefreshing => '刷新中...';

  @override
  String get settingsLanguage => '界面语言';

  @override
  String get darkMode => '深色模式';

  @override
  String get featureComingSoon => '暂未开放';

  @override
  String get refreshFailed => '刷新失败，本地会话仍然保留。';

  @override
  String syncDownloadFailed(String reason) {
    return '下载会话失败：$reason\n仍显示本地记录。';
  }

  @override
  String syncUploadFailed(String reason) {
    return '上传会话失败：$reason\n内容已保留在本地，稍后重试同步。';
  }

  @override
  String localStorageFailed(String reason) {
    return '本地保存或读取失败：$reason';
  }

  @override
  String get syncConflictRetry =>
      '服务端有更新的会话版本，本次上传未全部接收。本地内容仍保留且未标记为已同步，请刷新核对。';

  @override
  String get syncAddressMissing => '未配置同步地址，请检查 .env 中的 SYNC_URL / WS_URL。';

  @override
  String get connectionAddressMissing =>
      '未配置服务器地址，请检查 .env 中的 WS_URL / WS_URLS。';

  @override
  String connectionFailed(String reason) {
    return '连接服务器失败：$reason';
  }

  @override
  String connectionLost(String reason) {
    return '与服务器的连接已中断：$reason';
  }

  @override
  String get failureTimeout => '连接超时，请检查网络或服务器是否在线。';

  @override
  String get failureInvalidResponse => '服务器返回的内容格式不正确。';

  @override
  String failureNetwork(String reason) {
    return '网络连接失败：$reason';
  }

  @override
  String get failureSecureConnection => '安全连接失败，请检查 HTTPS/WSS 证书和设备时间。';

  @override
  String get failureUnknown => '服务器未提供具体原因。';

  @override
  String get finalizeTimedOut => '等待服务端收尾超时。现有内容会保存到本地，未完成内容可稍后同步。';

  @override
  String finalizeFailed(String reason) {
    return '服务端收尾失败：$reason';
  }

  @override
  String get learningDetailsTitle => '词句详情';

  @override
  String get learningEditTokenTitle => '修改转写';

  @override
  String get learningEditTokenHint => '输入修正后的文字';

  @override
  String get learningEditOffsetError => '这个词的位置已与转写不一致，请重新打开详情后再试。';

  @override
  String get learningHistoryTitle => '查词记录';

  @override
  String get learningExplanationLanguage => '解释语言';

  @override
  String get learningSelectHint => '选择一个词或连续词组以查看解释。';

  @override
  String get learningMeaning => '含义';

  @override
  String get learningReading => '读音';

  @override
  String get learningTranslation => '翻译';

  @override
  String get learningPartOfSpeech => '词性';

  @override
  String get learningBreakdown => '词句拆解';

  @override
  String get learningUsageHint => '用法提示';

  @override
  String get learningAskMore => '补充解释';

  @override
  String get learningCommonUsage => '当前词句的常见用法';

  @override
  String get learningEverydayAlternatives => '更常见的日常同义表达';

  @override
  String get learningContextGrammar => '当前语境与语法说明';

  @override
  String get learningCustomQuestion => '针对这个词句继续提问';

  @override
  String get actionSend => '发送';

  @override
  String learningLookupFailed(String reason) {
    return '查询失败：$reason';
  }

  @override
  String audioCaptureFailed(String reason) {
    return '音频处理失败：$reason';
  }
}
