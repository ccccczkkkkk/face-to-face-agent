import 'package:face_agent/l10n/app_localizations.dart';
import 'package:face_agent/learning_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('subtitle mode label is localized', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Text(AppLocalizations.of(context)!.sessionModeSubtitle),
          ),
        ),
      ),
    );

    expect(find.text('Subtitle Mode'), findsOneWidget);
  });

  test('LearningClient reports HTTP status before decoding non-JSON body', () async {
    dotenv.testLoad(fileInput: 'SYNC_URL=http://learning.test');
    String? requestedPath;
    final client = LearningClient(
      client: MockClient((request) async {
        requestedPath = request.url.path;
        return http.Response('<html>502 Bad Gateway</html>', 502);
      }),
    );

    await expectLater(
      client.getSession('session/with space'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('HTTP 502'),
        ),
      ),
    );
    expect(requestedPath, contains('session%2Fwith%20space'));
  });
}
