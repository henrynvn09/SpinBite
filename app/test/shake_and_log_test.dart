import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:app/main.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/shake_detector.dart';
import 'package:app/widgets/dietary_settings_sheet.dart';
import 'package:app/widgets/report_problem_modal.dart';
import 'mocks/mock_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LogService Tests', () {
    late LogService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = LogService.instance;
      await service.init();
      service.clearLogs();
    });

    test('Buffers log messages across various severity levels', () {
      service.info('TEST', 'Information message');
      service.warn('TEST', 'Warning message');
      service.error('TEST', 'Error message');
      service.debug('TEST', 'Debug message');

      final logs = service.logs;
      expect(logs.length, 4);
      expect(logs[0].level, 'INFO');
      expect(logs[0].message, 'Information message');
      expect(logs[1].level, 'WARN');
      expect(logs[2].level, 'ERROR');
      expect(logs[3].level, 'DEBUG');
    });

    test('Enforces circular buffer limit of 200 items', () {
      for (int i = 0; i < 210; i++) {
        service.info('LOOP', 'Item $i');
      }

      final logs = service.logs;
      expect(logs.length, 200);
      expect(logs.first.message, 'Item 10');
      expect(logs.last.message, 'Item 209');
    });

    test('Exports logs to valid JSON schema', () {
      service.info('EXPORT', 'Test record');
      final jsonStr = service.exportLogsAsJson();
      final decoded = jsonDecode(jsonStr);

      expect(decoded['app'], 'SpinBite');
      expect(decoded['entryCount'], 1);
      expect(decoded['logs'], isA<List>());
      expect(decoded['logs'][0]['message'], 'Test record');
    });

    test('Toggles and persists shake-to-report setting', () async {
      final prefs = await SharedPreferences.getInstance();
      await service.setShakeToReportEnabled(false, prefs: prefs);
      expect(service.isShakeToReportEnabled, false);
      expect(prefs.getBool(LogService.prefShakeKey), false);

      await service.setShakeToReportEnabled(true, prefs: prefs);
      expect(service.isShakeToReportEnabled, true);
      expect(prefs.getBool(LogService.prefShakeKey), true);
    });

    test('Packages diagnostic logs during sendLogs()', () async {
      service.info('NET', 'Request 200 OK');
      final result = await service.sendLogs(userFeedback: 'Test error report');
      expect(result['success'], true);
      expect(result['entriesCount'], greaterThanOrEqualTo(1));
      expect(result['payload']['user_feedback'], 'Test error report');
    });

    test('sendLogs() triggers telemetry dispatcher and records report ID', () async {
      Map<String, dynamic>? receivedPayload;
      service.setTelemetryDispatcher((payload) async {
        receivedPayload = payload;
        return {
          'status': 'received',
          'report_id': 'rpt_unit_test_999',
          'entries_stored': 2,
        };
      });

      service.info('UNIT', 'Test message 1');
      service.info('UNIT', 'Test message 2');

      final result = await service.sendLogs(userFeedback: 'Feedback message');

      expect(result['success'], true);
      expect(result['reportId'], 'rpt_unit_test_999');
      expect(receivedPayload, isNotNull);
      expect(receivedPayload!['user_feedback'], 'Feedback message');

      service.setTelemetryDispatcher(null);
    });
  });

  group('ShakeDetector Tests', () {
    late StreamController<UserAccelerometerEvent> streamController;
    late LogService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = LogService.instance;
      service.clearLogs();
      await service.init();
      await service.setShakeToReportEnabled(true);
      streamController = StreamController<UserAccelerometerEvent>.broadcast();
    });

    tearDown(() {
      streamController.close();
    });

    test('Detects shake when acceleration exceeds threshold', () async {
      int shakeCount = 0;
      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        shakeThreshold: 15.0,
        stream: streamController.stream,
        logService: service,
      );

      detector.startListening();

      // Normal movement below threshold (10 m/s^2)
      streamController.add(UserAccelerometerEvent(6.0, 6.0, 4.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 0);

      // Vigorous shake exceeding threshold (sqrt(12^2 + 12^2 + 10^2) = ~19.6 m/s^2)
      streamController.add(UserAccelerometerEvent(12.0, 12.0, 10.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 1);

      detector.stopListening();
    });

    test('Suppresses secondary shakes within cooldown window', () async {
      int shakeCount = 0;
      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        shakeThreshold: 15.0,
        cooldown: const Duration(milliseconds: 500),
        stream: streamController.stream,
        logService: service,
      );

      detector.startListening();

      // First shake
      streamController.add(UserAccelerometerEvent(15.0, 10.0, 5.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 1);

      // Immediate second shake within 500ms cooldown window
      streamController.add(UserAccelerometerEvent(16.0, 11.0, 6.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 1);

      // Wait out cooldown
      await Future.delayed(const Duration(milliseconds: 500));

      // Third shake after cooldown
      streamController.add(UserAccelerometerEvent(15.0, 10.0, 5.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 2);

      detector.stopListening();
    });

    test('Ignores shakes when shake-to-report is disabled', () async {
      int shakeCount = 0;
      await service.setShakeToReportEnabled(false);

      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        shakeThreshold: 15.0,
        stream: streamController.stream,
        logService: service,
      );

      detector.startListening();

      streamController.add(UserAccelerometerEvent(20.0, 20.0, 20.0, DateTime.now()));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(shakeCount, 0);

      detector.stopListening();
    });

    test('simulateShake triggers callback when enabled', () async {
      int shakeCount = 0;
      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        stream: streamController.stream,
        logService: service,
      );

      detector.simulateShake();
      expect(shakeCount, 1);
    });
  });

  group('ReportProblemModal Widget Tests', () {
    late LogService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = LogService.instance;
      service.clearLogs();
      await service.init();
      await service.setShakeToReportEnabled(true);
    });

    testWidgets('Renders Messenger-styled modal elements and respects 50% max height', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ReportProblemModal.show(context),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      // Open modal
      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Verify modal is displayed
      expect(find.byType(ReportProblemModal), findsOneWidget);

      // Verify height is constrained within 50% of screen height
      final modalFinder = find.byType(ReportProblemModal);
      final modalSize = tester.getSize(modalFinder);
      const expectedMaxHeight = 600.0 * 0.5; // standard test window height is 600
      expect(modalSize.height, lessThanOrEqualTo(expectedMaxHeight));

      // Verify elements matching Messenger layout
      expect(find.byType(ShakeDeviceIllustration), findsOneWidget);
      expect(find.text('Report a technical problem'), findsOneWidget);
      expect(find.textContaining('If a feature or product isn\'t working correctly'), findsOneWidget);
      expect(find.textContaining('Learn more'), findsOneWidget);
      expect(find.text('Shake device to report a problem'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('Close button dismisses modal', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ReportProblemModal.show(context),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportProblemModal), findsOneWidget);

      // Tap close button (top right x)
      final closeButton = find.bySemanticsLabel('Close report dialog');
      expect(closeButton, findsOneWidget);
      await tester.tap(closeButton);
      await tester.pumpAndSettle();

      expect(find.byType(ReportProblemModal), findsNothing);
    });

    testWidgets('Toggling switch updates shake preference', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ReportProblemModal.show(context),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      final switchFinder = find.byType(Switch);
      expect(switchFinder, findsOneWidget);

      // Toggle switch OFF
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      expect(service.isShakeToReportEnabled, false);

      // Toggle switch back ON
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      expect(service.isShakeToReportEnabled, true);
    });

    testWidgets('Continue button sends diagnostic logs and shows confirmation SnackBar', (WidgetTester tester) async {
      service.info('TEST', 'Sample log event');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ReportProblemModal.show(context),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Tap Continue
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Verify modal dismissed and SnackBar shown
      expect(find.byType(ReportProblemModal), findsNothing);
      expect(find.textContaining('Diagnostic logs'), findsOneWidget);
      expect(find.textContaining('collected. Thank you!'), findsOneWidget);
    });

    testWidgets('Top bar hides sound and bug report buttons while showing history and settings', (WidgetTester tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const SpinBiteApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Bug report and sound buttons are hidden from top bar
      expect(find.byTooltip('Report a problem'), findsNothing);
      expect(find.byTooltip('Mute sound effects'), findsNothing);
      expect(find.byTooltip('Unmute sound effects'), findsNothing);

      // Minimalist history and settings icons are present
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    });

    testWidgets('Dietary settings sheet includes hidden Report an error button that launches modal', (WidgetTester tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const SpinBiteApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Open Settings sheet
      final settingsButton = find.byIcon(Icons.settings_outlined);
      expect(settingsButton, findsOneWidget);
      await tester.tap(settingsButton);
      await tester.pumpAndSettle();

      // Verify settings sheet is rendered
      expect(find.byType(DietarySettingsSheet), findsOneWidget);
      expect(find.text('Dietary Preferences'), findsOneWidget);

      // Verify hidden 'Report an error' tile is present
      final reportErrorButton = find.text('Report an error');
      expect(reportErrorButton, findsOneWidget);

      // Tap 'Report an error'
      await tester.ensureVisible(reportErrorButton);
      await tester.tap(reportErrorButton);
      await tester.pumpAndSettle();

      // Verify settings sheet is closed and report modal is open
      expect(find.byType(DietarySettingsSheet), findsNothing);
      expect(find.byType(ReportProblemModal), findsOneWidget);
      expect(find.text('Report a technical problem'), findsOneWidget);
    });
  });
}
