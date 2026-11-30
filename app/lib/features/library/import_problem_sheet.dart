import 'package:flutter/material.dart';

import '../../core/parsing/epub_parser.dart' show ParseProblem;
import '../../l10n/l10n.dart';
import '../../services/system_links.dart';
import '../../ui/kit.dart';
import '../settings/feedback_sheet.dart';

/// A book that wouldn't open, said in words: why (copy-protected, scanned,
/// no text, damaged), what to do instead, and a way to tell us. [problem] is
/// null for a failure the app didn't expect ([details] has the error).
/// Returns true when the reader wants to choose another file.
Future<bool> showImportProblem(BuildContext context, {required String fileName, ParseProblem? problem, Object? details}) async {
  final again = await showKitSheet<bool>(
    context,
    title: tr('Couldn’t open “{file}”', {'file': fileName}),
    builder: (sheet) => _ImportProblem(fileName: fileName, problem: problem, details: details),
  );
  return again ?? false;
}

class _ImportProblem extends StatelessWidget {
  const _ImportProblem({required this.fileName, this.problem, this.details});

  final String fileName;
  final ParseProblem? problem;
  final Object? details;

  String get _why => switch (problem) {
        ParseProblem.drm => tr('It’s copy-protected (DRM), and Cloro can only open books without it. Many classics are free and DRM-free:'),
        ParseProblem.scanned =>
          tr('It’s a scanned PDF: pictures of pages, with no text Cloro can read. An EPUB of the same book, or a PDF with selectable text, will work.'),
        ParseProblem.noText => tr('There’s no text in it that Cloro can read. An EPUB of the same book usually works.'),
        ParseProblem.notBook || ParseProblem.damaged => tr('The file looks damaged, or isn’t an EPUB or PDF. Downloading it again often helps.'),
        null => tr('Something went wrong while opening it. Try once more, and if it happens again, tell us.'),
      };

  /// The reason, as it goes to us.
  String get _reason => switch (problem) {
        ParseProblem.drm => 'copy-protected (DRM)',
        ParseProblem.scanned => 'scanned PDF',
        ParseProblem.noText => 'no readable text',
        ParseProblem.notBook || ParseProblem.damaged => 'damaged or not an EPUB/PDF',
        null => 'unexpected error: $details',
      };

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    void open(String url) async {
      if (!await SystemLinks.openUrl(url) && context.mounted) {
        showKitToast(context, url, icon: Icons.link_rounded);
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(_why, style: kit.body),
      if (problem == ParseProblem.drm) ...[
        const SizedBox(height: 6),
        KitRow(icon: Icons.public_rounded, title: 'Project Gutenberg', subtitle: tr('70,000 free classics'), onTap: () => open(SystemLinks.gutenberg)),
        KitRow(icon: Icons.auto_stories_rounded, title: 'Standard Ebooks', subtitle: tr('Free classics, carefully made'), onTap: () => open(SystemLinks.standardEbooks)),
      ],
      const SizedBox(height: 18),
      KitButton(
        label: tr('Choose another file'),
        icon: Icons.file_open_rounded,
        expand: true,
        onPressed: () => Navigator.of(context).pop(true),
      ),
      const SizedBox(height: 10),
      KitButton.secondary(
        label: tr('Tell us about it'),
        icon: Icons.mail_outline_rounded,
        expand: true,
        onPressed: () {
          Navigator.of(context).pop(false);
          showFeedbackSheet(context, kind: FeedbackKind.problem, message: 'Couldn’t import “$fileName”: $_reason');
        },
      ),
    ]);
  }
}
