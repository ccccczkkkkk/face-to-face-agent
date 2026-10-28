# Face Agent

Language: [English](#english) | [中文](#中文) | [日本語](#日本語)

Media: screenshots / GIF demos can be added here later.

---

## English

A Flutter client for language-learning support. It captures live audio, sends it to a WebSocket backend, and displays transcription, translation, summaries, important items, and context-aware conversation assistance.

The current focus is a Windows sidebar experience that can sit beside videos, lessons, or calls.

### Main Features

#### Subtitle Mode

Designed for following videos or lessons in a narrow Windows sidebar.

- Live transcription and translation
- Manual multilingual summaries of new transcription
- Conversation assistance using recent transcript context and user requests
- Important item list with `kind / priority / urgency`
- Language switching for summaries and important items
- Copy buttons for transcription, translation, summary, and important items
- System audio or microphone audio can be sent to the server
- Local WAV saving for captured audio
- Local SQLite session storage and background server sync
- Retired conversation histories remain accessible through the subtitle page

#### Learning Mode

- Reuses live audio transcription and translation without summary/background-assistant tasks
- Displays Japanese and Chinese as selectable token blocks with continuous phrase selection
- Opens an expandable Windows detail panel or Android draggable sheet for contextual lookup
- Saves dictionary/AI explanations, three fixed follow-ups, and custom questions for later study

### Platform Notes

- Windows is the primary target right now.
- Android native microphone recording supports background and screen-off capture.
- Windows UI is optimized for a `460 x 960` vertical sidebar window.
- Windows audio uses `24kHz mono PCM16`.
- Chrome process audio capture is currently not part of the main subtitle workflow; system audio is the stable path.

### Setup

```bash
flutter pub get
```

Create a local `.env` file from `.env.example` and fill in your server values.

### Run

Windows:

```bash
flutter run -d windows
```

Android:

```bash
flutter run -d android
```

### Build Windows

```bash
flutter build windows
```

The distributable Windows app is the full folder:

```text
build/windows/x64/runner/Release/
```

Do not copy only `face_agent.exe`; keep the `data` folder and DLL files together.

### Release Builds

The Git-ignored local `build-release.cmd` / `build-release.ps1` scripts read the current version from `pubspec.yaml` and build Windows Release and Android APK packages. They never change the version, create commits, or create tags.

```powershell
.\build-release.cmd
.\build-release.cmd -OutputDirectory "D:\FaceAgentBuilds"
```

Output defaults to `dist/face_agent-v<version>-build<number>-<commit>[-dirty]-<timestamp>-<suffix>/`. `build-result.json` records the version, Git commit/branch, working-tree state, build time, and platform results, so test builds can be distinguished without adding a version-management workflow. Android requires JDK 17/21; use `-JdkHome` if needed.

### Project Structure

- `lib/home_page.dart`: home page and session list
- `lib/ws_test_page.dart`: session page, WebSocket flow, recording control
- `lib/windows_session_sidebar.dart`: Windows sidebar layout
- `lib/conversation_session.dart`: session and summary models
- `lib/learning_workspace.dart`: token selection and learning detail UI
- `lib/learning_client.dart`: learning lookup and follow-up API client
- `lib/session_storage.dart`: local persistence
- `windows/runner/native_audio_plugin.cpp`: Windows native audio capture
- `android/app/src/main/kotlin/com/wanderoel/face_agent/MainActivity.kt`: Android native audio entry

---

## 中文

Face Agent 是一个用于语言学习辅助的 Flutter 客户端。它可以采集实时音频，发送到 WebSocket 服务端，并显示转写、翻译、内容总结、重要事项和基于上下文的对话辅助。

当前主要目标是 Windows 竖向侧边栏体验，适合放在视频、课程或通话旁边作为参考字幕和学习辅助。

### 主要功能

#### 字幕模式

适合跟看视频、课程或长时间音频内容。

- 实时转写和翻译
- 手动总结新增转写，支持多语言
- 根据近期转写上下文和用户需求提供对话表达辅助
- 重要事项列表，显示 `kind / priority / urgency`
- 总结和重要事项支持语言切换
- 转写、翻译、总结、重要事项都支持一键复制
- 可选择发送系统音频或麦克风音频给服务端
- 采集音频会本地保存为 WAV 文件
- SQLite 本地会话保存和后台服务端同步
- 旧对话模式历史保留，通过字幕页打开

#### 学习模式

- 复用实时录音、转写和翻译，不运行总结、重要事项及对话辅助任务
- 日文和中文以可选择的 token 块显示，支持同句连续多选
- Windows 展开侧边详情，Android 使用可拖动底部面板
- 保存词典/AI 解释、三类固定补充和自定义问题，供之后复习

### 平台说明

- 当前主要开发目标是 Windows。
- Android 原生麦克风支持后台和息屏录音。
- Windows 界面默认按 `460 x 960` 竖向侧边栏优化。
- Windows 音频使用 `24kHz mono PCM16`。
- Chrome 进程音频暂时不作为字幕模式主流程；系统音频是目前更稳定的路径。

### 安装

```bash
flutter pub get
```

根据 `.env.example` 创建本地 `.env` 文件，并填写服务端地址。

### 运行

Windows:

```bash
flutter run -d windows
```

Android:

```bash
flutter run -d android
```

### 构建 Windows 版

```bash
flutter build windows
```

Windows 可分发内容是整个目录：

```text
build/windows/x64/runner/Release/
```

不要只复制 `face_agent.exe`，需要把 `data` 文件夹和 DLL 文件一起保留。

### 版本与打包

已加入 Git 忽略规则的本地 `build-release.cmd` / `build-release.ps1` 只读取当前 `pubspec.yaml` 的版本，打包 Windows Release 和 Android APK，不修改版本号、不创建 commit 或 tag。

```powershell
.\build-release.cmd
.\build-release.cmd -OutputDirectory "D:\FaceAgentBuilds"
```

默认输出到 `dist/face_agent-v<版本>-build<编号>-<commit>[-dirty]-<时间戳>-<后缀>/`。`build-result.json` 记录版本、Git commit/分支、工作树状态、构建时间和两端结果，便于区分每次人工测试或分发，不需要额外的版本创建流程。Android 需要 JDK 17/21，必要时通过 `-JdkHome` 指定。

### 项目结构

- `lib/home_page.dart`: 首页和会话列表
- `lib/ws_test_page.dart`: 会话页、WebSocket、录音控制
- `lib/windows_session_sidebar.dart`: Windows 侧边栏布局
- `lib/conversation_session.dart`: 会话、总结、重要事项模型
- `lib/learning_workspace.dart`: 分词选择和学习详情界面
- `lib/learning_client.dart`: 学习查询与补充解释 API 客户端
- `lib/session_storage.dart`: 本地保存
- `windows/runner/native_audio_plugin.cpp`: Windows 原生音频采集
- `android/app/src/main/kotlin/com/wanderoel/face_agent/MainActivity.kt`: Android 原生音频入口

---

## 日本語

Face Agent は、語学学習を支援する Flutter クライアントです。リアルタイム音声を取得して WebSocket サーバーへ送り、文字起こし、翻訳、要約、重要事項、文脈に沿った会話支援を表示します。

現在は、動画、授業、通話の横に置いて使える Windows 向けの縦型サイドバー体験を中心に開発しています。

### 主な機能

#### 字幕モード

動画、授業、長めの音声コンテンツを追いかける用途向けです。

- リアルタイム文字起こしと翻訳
- 新しい文字起こしの手動多言語要約
- 最近の文字起こしとユーザーの要望に基づく会話表現支援
- `kind / priority / urgency` を表示する重要事項リスト
- 要約と重要事項の言語切り替え
- 文字起こし、翻訳、要約、重要事項のコピー
- システム音声またはマイク音声をサーバーへ送信
- 取得した音声をローカル WAV として保存
- SQLite によるローカル保存とバックグラウンド同期
- 旧会話モードの履歴は字幕ページから引き続き開けます

#### 学習モード

- リアルタイム録音・文字起こし・翻訳を再利用し、要約や会話支援タスクは実行しません
- 日本語と中国語を選択可能なトークンとして表示し、同じ文の連続範囲を選べます
- Windows は横に詳細パネルを展開し、Android はドラッグ可能なボトムシートを表示します
- 辞書・AI の説明、3 種類の追加説明、自由質問を保存して後の復習に利用できます

### プラットフォームメモ

- 現在の主な対象は Windows です。
- Android のネイティブマイクはバックグラウンド・画面オフでの録音に対応します。
- Windows UI は `460 x 960` の縦型サイドバーを前提に調整しています。
- Windows 音声は `24kHz mono PCM16` を使用します。
- Chrome プロセス音声は現在、字幕モードのメイン経路ではありません。安定経路はシステム音声です。

### セットアップ

```bash
flutter pub get
```

`.env.example` をもとにローカルの `.env` を作成し、サーバー設定を入力してください。

### 実行

Windows:

```bash
flutter run -d windows
```

Android:

```bash
flutter run -d android
```

### Windows ビルド

```bash
flutter build windows
```

配布する Windows アプリは次のフォルダ全体です。

```text
build/windows/x64/runner/Release/
```

`face_agent.exe` だけでなく、`data` フォルダと DLL ファイルも一緒に配置してください。

### バージョンとパッケージ作成

Git の対象外にしているローカルの `build-release.cmd` / `build-release.ps1` は、現在の `pubspec.yaml` のバージョンを読み取り、Windows Release と Android APK を作成します。バージョン変更、commit、tag の作成は行いません。

```powershell
.\build-release.cmd
.\build-release.cmd -OutputDirectory "D:\FaceAgentBuilds"
```

標準の出力先は `dist/face_agent-v<version>-build<number>-<commit>[-dirty]-<日時>-<接尾辞>/` です。`build-result.json` にバージョン、Git commit・ブランチ、作業ツリーの状態、作成日時と両プラットフォームの結果を記録し、テストや配布ビルドを区別できます。Android には JDK 17/21 が必要です。必要に応じて `-JdkHome` で指定してください。

### プロジェクト構成

- `lib/home_page.dart`: ホーム画面とセッション一覧
- `lib/ws_test_page.dart`: セッション画面、WebSocket、録音制御
- `lib/windows_session_sidebar.dart`: Windows サイドバー UI
- `lib/conversation_session.dart`: セッション、要約、重要事項モデル
- `lib/session_storage.dart`: ローカル保存
- `windows/runner/native_audio_plugin.cpp`: Windows ネイティブ音声取得
- `android/app/src/main/kotlin/com/wanderoel/face_agent/MainActivity.kt`: Android ネイティブ音声入口

---

## Development Notes

- UI supports Chinese, Japanese, and English localization.
- Keep new visible UI text in l10n files.
- On this Windows setup, PowerShell may display Chinese/Japanese text as mojibake even when Flutter and Android Studio display it correctly.
- Flutter verification commands may need approval/escalation in Codex:
  - `dart format`
  - `flutter analyze`
  - `flutter build windows`
