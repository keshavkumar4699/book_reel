import 'package:flutter/material.dart';

import '../../core/segmentation/rule_segmenter.dart';
import '../../data/cut_reports.dart';
import '../../l10n/l10n.dart';
import '../../ui/kit.dart';

/// "This cut feels wrong": what's off (optional), then Send. A reel too long
/// or too short can also change the card length from here on. Returns the
/// problem and the length step (-1 shorter, 1 longer, 0 as it is), or null.
Future<(CutProblem?, int)?> showCutReportSheet(BuildContext context, {required CardLength length}) => showKitSheet<(CutProblem?, int)>(
  context,
  title: tr('This cut feels wrong'),
  subtitle: tr('What’s off? Your report helps us cut better'),
  builder: (_) => CutReportSheet(length: length),
);

class CutReportSheet extends StatefulWidget {
  const CutReportSheet({super.key, required this.length});

  /// The card length now.
  final CardLength length;

  @override
  State<CutReportSheet> createState() => _CutReportSheetState();
}

class _CutReportSheetState extends State<CutReportSheet> {
  CutProblem? _problem;

  @override
  Widget build(BuildContext context) {
    final step = switch (_problem) {
      CutProblem.tooLong when widget.length.index > 0 => -1,
      CutProblem.tooShort when widget.length.index < CardLength.values.length - 1 => 1,
      _ => 0,
    };
    void send(int lengthStep) => Navigator.of(context).pop((_problem, lengthStep));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in CutProblem.values)
              KitChip(label: p.label, selected: _problem == p, onTap: () => setState(() => _problem = _problem == p ? null : p)),
          ],
        ),
        const SizedBox(height: 20),
        if (step != 0) ...[
          KitButton.secondary(
            label: step < 0 ? tr('Send, and use shorter cards') : tr('Send, and use longer cards'),
            icon: step < 0 ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
            expand: true,
            onPressed: () => send(step),
          ),
          const SizedBox(height: 10),
        ],
        KitButton(label: tr('Send report'), icon: Icons.send_rounded, expand: true, onPressed: () => send(0)),
      ],
    );
  }
}
