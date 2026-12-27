import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/utils/context_ext.dart';
import '../../../content/content_actions.dart';
import '../../domain/entities/chat.dart';

/// An answer's formatted text. Source numbers such as [1] can be tapped.
class AnswerMarkdown extends StatelessWidget {
  final String text;
  final List<ChatSource> sources;
  final ValueChanged<ChatSource> onSource;

  const AnswerMarkdown({super.key, required this.text, required this.sources, required this.onSource});

  static final RegExp _marksBeforeStop = RegExp(r'\s*((?:\[\d+(?:,\s*\d+)*\]\s?)+)([.,;])');
  static final RegExp _marks = RegExp(r'\[(\d+(?:\s*,\s*\d+)*)\](?!\()');
  static const String _sourceLink = '#source-';

  static final RegExp _tableRow = RegExp(r'^\s*\|(.+)\|\s*$', multiLine: true);

  int get _columns => _tableRow.firstMatch(text)?[1]!.split('|').length ?? 0;

  /// Turns [1] and [1, 2] into links, but only for sources that exist.
  String get _linked => text
      .replaceAllMapped(_marksBeforeStop, (m) => '${m[2]} ${m[1]!.trim()}')
      .replaceAllMapped(_marks, (m) {
        final numbers = m[1]!.split(',').map((n) => int.parse(n.trim()));
        final known = numbers.every((n) => sources.any((s) => s.number == n));
        return known ? numbers.map((n) => '[$n]($_sourceLink$n)').join(' ') : m[0]!;
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final body = context.text.bodyLarge!.copyWith(color: c.textPrimary, height: 1.55);
    return MarkdownBody(
      data: _linked,
      onTapLink: (_, href, _) {
        if (href == null) return;
        if (!href.startsWith(_sourceLink)) {
          openExternalUrl(context, href);
          return;
        }
        final number = int.parse(href.substring(_sourceLink.length));
        onSource(sources.firstWhere((s) => s.number == number));
      },
      // Pictures in an answer could only come from outside our data.
      imageBuilder: (_, _, _) => const SizedBox.shrink(),
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: body,
        listBullet: body.copyWith(color: c.textTertiary),
        strong: body.copyWith(fontWeight: FontWeight.w700),
        a: context.text.labelMedium!.copyWith(color: c.accent, fontWeight: FontWeight.w700),
        blockSpacing: AppDimensions.p10,
        listIndent: AppDimensions.p20,
        // Up to 3 columns share the width. Wider tables scroll sideways.
        tableColumnWidth: _columns <= 3 ? const FlexColumnWidth() : const FixedColumnWidth(128),
        tableHead: context.text.labelMedium!.copyWith(color: c.textSecondary),
        tableBody: context.text.bodyMedium!.copyWith(color: c.textPrimary),
        tableBorder: TableBorder.all(color: c.border, borderRadius: AppDimensions.roundedSm),
        tableCellsPadding: const EdgeInsets.symmetric(horizontal: AppDimensions.p10, vertical: AppDimensions.p8),
      ),
    );
  }
}
