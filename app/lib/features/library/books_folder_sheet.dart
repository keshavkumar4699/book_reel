import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/book.dart';
import '../../l10n/l10n.dart';
import '../../services/books_folder.dart';
import '../../services/system_links.dart';
import '../../ui/haptics.dart';
import '../../ui/kit.dart';

/// The books folder (Library and Settings): choose one, look for new books
/// in it now, choose another, or stop importing from it.
Future<void> showBooksFolder(BuildContext context, WidgetRef ref) async {
  final folder = ref.read(booksFolderProvider);
  final notifier = ref.read(booksFolderProvider.notifier);
  if (!folder.chosen) {
    final go = await showKitConfirm(
      context,
      title: tr('Import books automatically'),
      message: tr('Pick a folder on your phone, like Download/Books. Every EPUB or PDF you put in it shows up in your Library by itself.'),
      confirm: tr('Choose folder'),
    );
    if (!go || !context.mounted) return;
    final added = await notifier.choose();
    if (context.mounted) reportBooksFolder(context, ref.read(booksFolderProvider), added);
    return;
  }
  final action = await showKitActions<String>(
    context,
    title: folder.name == null || folder.name!.isEmpty ? tr('Books folder') : folder.name,
    subtitle: folder.unavailable
        ? tr('Cloro can’t read this folder any more (moved, deleted, or its access taken back). Choose it again.')
        : tr('Every EPUB or PDF you put in this folder shows up in your Library by itself.'),
    actions: [
      if (folder.skipped.isNotEmpty)
        KitAction('skipped', trn(folder.skipped.length, '{n} file couldn’t be opened', '{n} files couldn’t be opened'), icon: Icons.error_outline_rounded),
      if (!folder.unavailable) KitAction('scan', tr('Look for new books now'), icon: Icons.refresh_rounded),
      KitAction('choose', folder.unavailable ? tr('Choose it again') : tr('Choose another folder'), icon: Icons.folder_open_rounded),
      KitAction('stop', tr('Stop importing from this folder'), icon: Icons.folder_off_outlined, destructive: true),
    ],
  );
  if (!context.mounted) return;
  switch (action) {
    case 'skipped':
      await showSkippedBooks(context, folder);
    case 'scan':
      final added = await notifier.scan(force: true);
      if (context.mounted) reportBooksFolder(context, ref.read(booksFolderProvider), added);
    case 'choose':
      final added = await notifier.choose();
      if (context.mounted) reportBooksFolder(context, ref.read(booksFolderProvider), added);
    case 'stop':
      Haptics.press();
      await notifier.forget();
      if (context.mounted) showKitToast(context, tr('Books in your Library stay; new ones in the folder won’t be added'), icon: Icons.folder_off_outlined);
  }
}

/// What a look in the folder found. [added] null: no folder was chosen.
void reportBooksFolder(BuildContext context, BooksFolderState folder, List<BookMeta>? added) {
  if (added == null || !folder.chosen) return;
  final name = folder.name == null || folder.name!.isEmpty ? tr('your books folder') : folder.name!;
  if (folder.unavailable) {
    showKitToast(context, tr('Can’t read {folder}. Choose it again.', {'folder': name}), icon: Icons.folder_off_outlined);
  } else if (added.isEmpty && folder.skipped.isNotEmpty) {
    // Not in silence: what couldn't be opened, and why, a tap away.
    showKitToast(
      context,
      trn(folder.skipped.length, '{n} file in {folder} couldn’t be opened', '{n} files in {folder} couldn’t be opened', {'folder': name}),
      icon: Icons.error_outline_rounded,
      actionLabel: tr('See why'),
      onAction: () => showSkippedBooks(context, folder),
    );
  } else if (added.isEmpty) {
    showKitToast(context, tr('No new books in {folder}', {'folder': name}), icon: Icons.folder_outlined);
  } else {
    Haptics.success();
    showKitToast(context, trn(added.length, 'Added {n} book from {folder}', 'Added {n} books from {folder}', {'folder': name}), emoji: '📚');
  }
}

/// The files in the folder that couldn't be opened, each with why; where to
/// find free DRM-free books when any were copy-protected.
Future<void> showSkippedBooks(BuildContext context, BooksFolderState folder) => showKitSheet<void>(
      context,
      title: trn(folder.skipped.length, '{n} file couldn’t be opened', '{n} files couldn’t be opened'),
      subtitle: tr('Each one is left alone until the file changes.'),
      builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        KitGroup(children: [
          for (final s in folder.skipped) KitRow(icon: Icons.insert_drive_file_outlined, title: s.name, subtitle: skippedReason(s.why), chevron: false),
        ]),
        if (folder.skipped.any((s) => s.why == 'drm')) ...[
          const SizedBox(height: 8),
          KitRow(icon: Icons.public_rounded, title: 'Project Gutenberg', subtitle: tr('70,000 free classics'), onTap: () => SystemLinks.openUrl(SystemLinks.gutenberg)),
          KitRow(icon: Icons.auto_stories_rounded, title: 'Standard Ebooks', subtitle: tr('Free classics, carefully made'), onTap: () => SystemLinks.openUrl(SystemLinks.standardEbooks)),
        ],
      ]),
    );

/// Why a file couldn't be opened, in words.
String skippedReason(String why) => switch (why) {
      'drm' => tr('Copy-protected (DRM)'),
      'scanned' => tr('A scanned PDF, with no text to read'),
      'noText' => tr('No text Cloro can read'),
      'damaged' || 'notBook' => tr('Damaged, or not an EPUB or PDF'),
      'tooBig' => tr('Too big to import (over 150 MB)'),
      _ => tr('Couldn’t be read'),
    };
