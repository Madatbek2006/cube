import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/l10n/l10n.dart';
import 'package:cube/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Locale _resolve(List<String> codes) => resolveAppLocale(
  [for (final c in codes) Locale(c)],
  AppLocalizations.supportedLocales,
);

void main() {
  group('resolveAppLocale', () {
    test('поддерживаемый язык системы берётся как есть', () {
      expect(_resolve(['uz']), const Locale('uz'));
      expect(_resolve(['ru']), const Locale('ru'));
      expect(_resolve(['en']), const Locale('en'));
    });

    test('регион не мешает: uz_UZ → uz, en_GB → en', () {
      expect(
        resolveAppLocale(
          const [Locale('uz', 'UZ'), Locale('en', 'GB')],
          AppLocalizations.supportedLocales,
        ),
        const Locale('uz'),
      );
    });

    test('Центральная Азия без своего перевода — русский', () {
      expect(_resolve(['kk']), const Locale('ru'));
      expect(_resolve(['tg', 'en']), const Locale('ru'));
    });

    test('остальной мир — английский, порядок предпочтений важен', () {
      expect(_resolve(['de']), const Locale('en'));
      expect(_resolve(['fr', 'uz']), const Locale('uz'));
      expect(_resolve([]), const Locale('en'));
    });
  });

  group('переключение языка в настройках', () {
    setUp(() {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({Progress.kLevelKey: 7});
      Sfx.muted = true;
      Settings.haptics.value = false;
      Settings.language.value = 'ru';
    });
    tearDown(() => Settings.language.value = null);

    testWidgets('язык меняется на лету и сохраняется', (tester) async {
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      expect(find.text('ИГРАТЬ'), findsOneWidget);
      expect(find.text('Уровень 7'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Настройки'), findsOneWidget);

      // Открытая шторка переводится целиком, включая заголовок.
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Sound'), findsOneWidget);
      expect(find.text('RESET PROGRESS'), findsOneWidget);

      await tester.tap(find.text('O‘zbekcha'));
      await tester.pumpAndSettle();
      expect(find.text('Sozlamalar'), findsOneWidget);
      expect(find.text('Til'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('O‘YNASH'), findsOneWidget);
      expect(find.text('7-daraja'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('set_lang'), 'uz');
    });
  });
}
