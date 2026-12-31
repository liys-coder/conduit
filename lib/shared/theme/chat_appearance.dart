import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:conduit_core/persistence/preferences_store.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum ChatMetric {
  question(12, 28, 17),
  answer(12, 28, 17),
  composer(12, 26, 17),
  code(10, 24, 13),
  questionLeft(0, 120, 64),
  questionRight(0, 120, 16),
  answerLeft(0, 120, 16),
  answerRight(0, 120, 16);

  const ChatMetric(this.min, this.max, this.initial);
  final double min, max, initial;
  String get id => 'chat-metric-$name';
  double bounded(num value) =>
      value.isFinite ? value.roundToDouble().clamp(min, max) : initial;
}

@immutable
class ChatAppearance {
  const ChatAppearance({
    this.metrics = const {},
    this.font,
    this.fontError = false,
  });
  final Map<ChatMetric, double> metrics;
  final ({String family, String name})? font;
  final bool fontError;

  double operator [](ChatMetric key) => metrics[key] ?? key.initial;
  bool get customQuestion =>
      metrics.containsKey(ChatMetric.questionLeft) ||
      metrics.containsKey(ChatMetric.questionRight);
  bool get customInsets =>
      customQuestion ||
      metrics.containsKey(ChatMetric.answerLeft) ||
      metrics.containsKey(ChatMetric.answerRight);

  // Leave room for text and controls even in split screen and with large type.
  ({double left, double right}) insets(bool question, double width) {
    final left =
        this[question ? ChatMetric.questionLeft : ChatMetric.answerLeft];
    final right =
        this[question ? ChatMetric.questionRight : ChatMetric.answerRight];
    final total = left + right;
    final factor = total == 0 ? 1.0 : ((width - 184) / total).clamp(0.0, 1.0);
    return (left: left * factor, right: right * factor);
  }
}

final chatAppearanceProvider =
    NotifierProvider<ChatAppearanceController, ChatAppearance>(
      ChatAppearanceController.new,
    );

class ChatAppearanceController extends Notifier<ChatAppearance> {
  static const _fontKey = 'chat_font_v1';
  static const _metricsKey = 'chat_metrics_v1';
  static const _maxBytes = 32 * 1024 * 1024;
  static final _loaded = <String>{};
  int _generation = 0;

  @override
  ChatAppearance build() {
    final version = ++_generation;
    final metrics = <ChatMetric, double>{};
    for (final pair
        in PreferencesStore.getStringList(_metricsKey) ?? const <String>[]) {
      final parts = pair.split('=');
      if (parts.length != 2) continue;
      final key = ChatMetric.values.asNameMap()[parts.first];
      final value = double.tryParse(parts.last);
      if (key != null && value != null) metrics[key] = key.bounded(value);
    }
    final font = PreferencesStore.getStringList(_fontKey);
    if (font != null && font.length == 2 && _validId(font.first)) {
      unawaited(_restore(font.first, font.last, version));
    }
    return ChatAppearance(metrics: Map.unmodifiable(metrics));
  }

  Future<void> change(ChatMetric? key, [num? value]) async {
    final metrics = key == null
        ? <ChatMetric, double>{}
        : {...state.metrics, key: key.bounded(value!)};
    await PreferencesStore.putOrKeep(
      _metricsKey,
      metrics.isEmpty
          ? null
          : [for (final e in metrics.entries) '${e.key.name}=${e.value}'],
    );
    if (ref.mounted) {
      state = ChatAppearance(
        metrics: Map.unmodifiable(metrics),
        font: state.font,
        fontError: state.fontError,
      );
    }
  }

  static bool _validId(String id) => RegExp(r'^[0-9a-f]{64}$').hasMatch(id);
  static Future<File> _file(String id) async {
    if (!_validId(id)) {
      throw const FormatException();
    }
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'chat-fonts', '$id.font'));
  }

  Future<void> _restore(String id, String name, int version) async {
    try {
      final file = await _file(id);
      if (await file.length() > _maxBytes) {
        throw const FormatException();
      }
      final bytes = await file.readAsBytes();
      if (await compute(fontId, bytes) != id) {
        throw const FormatException();
      }
      final family = await _register(id, bytes);
      if (ref.mounted && version == _generation) {
        state = ChatAppearance(
          metrics: state.metrics,
          font: (family: family, name: name),
        );
      }
    } catch (_) {
      if (ref.mounted && version == _generation) {
        state = ChatAppearance(metrics: state.metrics, fontError: true);
      }
    }
  }

  static Future<String> _register(String id, Uint8List bytes) async {
    final family = 'Conduit-$id';
    if (!_loaded.contains(id)) {
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      _loaded.add(id);
    }
    return family;
  }

  Future<void> selectFont({required bool reset}) async {
    final old = PreferencesStore.getStringList(_fontKey)?.firstOrNull;
    String? id;
    ({String family, String name})? selected;
    try {
      if (!reset) {
        // Some Android document providers report fonts as octet-stream.
        final picked = await FilePicker.pickFile();
        if (picked == null || !ref.mounted) return;
        if (!const {
              '.ttf',
              '.otf',
            }.contains(p.extension(picked.name).toLowerCase()) ||
            (picked.lengthSync() ?? 0) > _maxBytes) {
          throw const FormatException();
        }
        final buffer = BytesBuilder(copy: false);
        await for (final chunk in picked.readAsByteStream()) {
          if (buffer.length + chunk.length > _maxBytes) {
            throw const FormatException();
          }
          buffer.add(chunk);
        }
        final bytes = buffer.takeBytes();
        final digest = await compute(fontId, bytes);
        id = digest;
        final family = await _register(digest, bytes);
        final file = await _file(digest);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
        selected = (family: family, name: p.basename(picked.name));
      }
      if (!ref.mounted) return;
      await PreferencesStore.putOrKeep(
        _fontKey,
        selected == null ? null : [id!, selected.name],
      );
      ++_generation;
      if (ref.mounted) {
        state = ChatAppearance(metrics: state.metrics, font: selected);
      }
      if (old != null && old != id && _validId(old)) {
        try {
          await (await _file(old)).delete();
        } on FileSystemException {
          // No longer referenced by the preference.
        }
      }
    } catch (_) {
      if (ref.mounted) {
        state = ChatAppearance(
          metrics: state.metrics,
          font: state.font,
          fontError: true,
        );
      }
    }
  }
}

// Check the SFNT directory before handing untrusted bytes to the font engine.
String fontId(Uint8List bytes) {
  if (bytes.length < 12 || bytes.length > ChatAppearanceController._maxBytes) {
    throw const FormatException();
  }
  final data = ByteData.sublistView(bytes);
  final header = data.getUint32(0);
  final count = data.getUint16(4);
  if ((header != 0x00010000 && header != 0x4f54544f) ||
      count == 0 ||
      12 + count * 16 > bytes.length) {
    throw const FormatException();
  }
  final tags = <String>{};
  for (var i = 0; i < count; i++) {
    final start = 12 + 16 * i;
    final offset = data.getUint32(start + 8);
    final length = data.getUint32(start + 12);
    if (offset + length > bytes.length) {
      throw const FormatException();
    }
    if (length > 0) tags.add(String.fromCharCodes(bytes, start, start + 4));
  }
  if (!tags.containsAll({'cmap', 'head', 'maxp', 'name'}) ||
      !tags.any(const {'glyf', 'CFF ', 'CFF2'}.contains)) {
    throw const FormatException();
  }
  return sha256.convert(bytes).toString();
}

class ChatMessageInsets extends StatelessWidget {
  const ChatMessageInsets({
    super.key,
    required this.reading,
    required this.question,
    required this.child,
  });
  final ChatAppearance reading;
  final bool question;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final insets = reading.insets(question, constraints.maxWidth);
      return Padding(
        padding: EdgeInsets.only(left: insets.left, right: insets.right),
        child: child,
      );
    },
  );
}
