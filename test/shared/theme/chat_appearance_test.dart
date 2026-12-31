import 'package:conduit/features/settings/chat_appearance_sections.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/shared/theme/app_theme.dart';
import 'package:conduit/shared/theme/chat_appearance.dart';
import 'package:conduit/shared/theme/theme_extensions.dart';
import 'package:conduit/shared/theme/tweakcn_themes.dart';
import 'package:conduit/shared/widgets/markdown/renderer/markdown_style.dart';
import 'package:conduit_core/persistence/preferences_store.dart';
import 'package:conduit_core/ports/key_value_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() => PreferencesStore.debugOverride(InMemoryKeyValueStore()));
  tearDown(PreferencesStore.debugReset);

  test(
    'independent margins and text sizes survive restart and reset',
    () async {
      final first = ProviderContainer();
      final controller = first.read(chatAppearanceProvider.notifier);
      await controller.change(ChatMetric.questionLeft, 0);
      await controller.change(ChatMetric.questionRight, 7);
      await controller.change(ChatMetric.answerLeft, 22);
      await controller.change(ChatMetric.answerRight, 9);
      await controller.change(ChatMetric.composer, 21);
      await controller.change(ChatMetric.code, 999);
      first.dispose();
      final second = ProviderContainer();
      addTearDown(second.dispose);
      final value = second.read(chatAppearanceProvider);
      expect(value.insets(true, 390), (left: 0.0, right: 7.0));
      expect(value.insets(false, 390), (left: 22.0, right: 9.0));
      expect(value[ChatMetric.composer], 21);
      expect(value[ChatMetric.code], 24);
      expect(value[ChatMetric.answer], 17);
      await second.read(chatAppearanceProvider.notifier).change(null);
      second.invalidate(chatAppearanceProvider);
      expect(second.read(chatAppearanceProvider).customInsets, isFalse);
      expect(second.read(chatAppearanceProvider)[ChatMetric.composer], 17);
    },
  );

  test('split views scale margins proportionally and leave content room', () {
    const reading = ChatAppearance(
      metrics: {ChatMetric.answerLeft: 120, ChatMetric.answerRight: 60},
    );
    final narrow = reading.insets(false, 244);
    expect(narrow, (left: 40.0, right: 20.0));
    expect(reading.insets(false, 160), (left: 0.0, right: 0.0));
  });

  test('invalid files and out-of-bounds font tables are rejected', () {
    expect(() => fontId(Uint8List(12)), throwsFormatException);
    final bytes = ByteData(28)
      ..setUint32(0, 65536)
      ..setUint16(4, 1)
      ..setUint32(20, 3000)
      ..setUint32(24, 500);
    expect(() => fontId(bytes.buffer.asUint8List()), throwsFormatException);
  });

  test('settings expose eight controls with distinct IDs', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));
    final sections = readingSections(l10n, const ChatAppearance());
    final items = sections.expand((section) => section.items);
    for (final metric in ChatMetric.values) {
      expect(
        items.singleWhere((item) => item.id == metric.id).value,
        metric.initial,
      );
    }
    expect(
      items.map((item) => item.id),
      containsAll([importChatFont, resetChatMetrics]),
    );
    expect(TweakcnThemes.all.map((t) => t.label(l10n)).toSet().length, 9);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('chat text, tables, code and insets on ${platform.name}', (
      tester,
    ) async {
      const reading = ChatAppearance(
        font: (family: 'TestFamily', name: 'Test.ttf'),
        metrics: {
          ChatMetric.question: 15,
          ChatMetric.answer: 21,
          ChatMetric.code: 19,
          ChatMetric.composer: 20,
          ChatMetric.questionLeft: 28,
          ChatMetric.questionRight: 12,
        },
      );
      const key = Key('row');
      await tester.pumpWidget(
        MaterialApp(
          theme: ReadingTheme.apply(
            AppTheme.light(TweakcnThemes.byId('solarized')),
            reading,
          ),
          home: const ChatMessageInsets(
            reading: reading,
            question: true,
            child: SizedBox.expand(key: key),
          ),
        ),
      );
      final context = tester.element(find.byKey(key));
      expect(tester.getTopLeft(find.byKey(key)).dx, 28);
      expect(tester.getSize(find.byKey(key)).width, 760);
      expect(context.chatStyle(ChatMetric.question).fontSize, 15);
      expect(context.chatStyle(ChatMetric.composer).fontSize, 20);
      final style = ConduitMarkdownStyle.fromTheme(context);
      expect(style.body.fontSize, 21);
      expect(style.body.fontFamily, 'TestFamily');
      expect(style.codeBlock.fontSize, 19);
      expect(style.codeBlock.fontFamily, isNot('TestFamily'));
      expect(style.tableCell.fontSize, greaterThan(15));
    }, variant: TargetPlatformVariant(<TargetPlatform>{platform}));
  }
}
