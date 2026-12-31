import 'package:conduit/core/services/native_sheet_bridge.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/shared/theme/chat_appearance.dart';

const importChatFont = 'chat-font-import';
const resetChatFont = 'chat-font-reset';
const resetChatMetrics = 'chat-metric-reset';

List<NativeSheetSectionConfig> readingSections(
  AppLocalizations s,
  ChatAppearance reading,
) {
  NativeSheetItemConfig action(
    String id,
    String title,
    String symbol, {
    String? subtitle,
  }) => NativeSheetItemConfig(
    id: id,
    actionId: id,
    actionValue: true,
    title: title,
    subtitle: subtitle,
    sfSymbol: symbol,
    showsDisclosure: false,
  );
  NativeSheetItemConfig slider(ChatMetric metric, String title) =>
      NativeSheetItemConfig(
        id: metric.id,
        title: title,
        kind: NativeSheetItemKind.slider,
        value: reading[metric],
        min: metric.min,
        max: metric.max,
        divisions: (metric.max - metric.min).toInt(),
      );

  return [
    NativeSheetSectionConfig(
      title: s.chatTypeface,
      items: [
        action(
          importChatFont,
          s.chatFontImport,
          'textformat',
          subtitle: reading.font?.name ?? s.system,
        ),
        if (reading.font != null || reading.fontError)
          action(resetChatFont, s.chatSystemFont, 'arrow.counterclockwise'),
      ],
      footer: reading.fontError ? s.chatFontError : null,
    ),
    NativeSheetSectionConfig(
      title: s.chatTypeSize,
      items: [
        slider(ChatMetric.question, s.chatMyMessages),
        slider(ChatMetric.answer, s.chatAnswers),
        slider(ChatMetric.composer, s.chatComposerSize),
        slider(ChatMetric.code, s.chatCodeSize),
      ],
    ),
    NativeSheetSectionConfig(
      title: s.chatMyMessages,
      items: [
        slider(ChatMetric.questionLeft, s.chatLeftSpace),
        slider(ChatMetric.questionRight, s.chatRightSpace),
      ],
    ),
    NativeSheetSectionConfig(
      title: s.chatAnswers,
      items: [
        slider(ChatMetric.answerLeft, s.chatLeftSpace),
        slider(ChatMetric.answerRight, s.chatRightSpace),
      ],
    ),
    NativeSheetSectionConfig(
      items: [
        action(resetChatMetrics, s.chatResetReading, 'arrow.counterclockwise'),
      ],
    ),
  ];
}
