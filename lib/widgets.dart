import 'package:flutter/material.dart';
import 'package:notefy/theme.dart';

// =====================================================================
//  NOTE ICON  (replaces Icons.sticky_note_2 everywhere in the app)
//  The picture is:  assets/images/app_icon/note_icon.png
//  pubspec.yaml must list it:
//        flutter:
//          assets:
//            - assets/images/app_icon/note_icon.png
//  It is a white shape that takes the color of the theme, like a normal icon.
//  If the file is missing, the normal Icons.sticky_note_2 is shown instead.
// =====================================================================
const String kNoteIcon = 'assets/images/app_icon/note_icon.png';

class NoteIcon extends StatelessWidget {
  final double? size;
  final Color? color;

  const NoteIcon({super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final iconSize = size ?? iconTheme.size ?? 24;
    final iconColor =
        color ?? iconTheme.color ?? Theme.of(context).colorScheme.onSurface;

    return Image.asset(
      kNoteIcon,
      width: iconSize,
      height: iconSize,
      color: iconColor,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      cacheWidth: (iconSize * 4).round(),
      // if the picture is missing, show the normal note icon instead
      errorBuilder: (context, error, stackTrace) =>
          Icon(Icons.sticky_note_2, size: iconSize, color: iconColor),
    );
  }
}

// Shows your image if [assetPath] is set, otherwise shows an icon.
// Colors default to the current theme color.
class ImagePlaceholder extends StatelessWidget {
  final String assetPath;
  final double width;
  final double height;
  final double radius;
  final bool circle;
  final IconData? icon; // null = the Notefy note icon
  final double iconSize;
  final Color? background;
  final Color? iconColor;

  const ImagePlaceholder({
    super.key,
    this.assetPath = '',
    required this.width,
    required this.height,
    this.radius = 12,
    this.circle = false,
    this.icon,
    this.iconSize = 28,
    this.background,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final placeholder = Container(
      width: width,
      height: height,
      color: background ?? scheme.primary,
      alignment: Alignment.center,
      child: icon == null
          ? NoteIcon(size: iconSize, color: iconColor ?? scheme.onPrimary)
          : Icon(icon, size: iconSize, color: iconColor ?? scheme.onPrimary),
    );

    final Widget content = assetPath.isEmpty
        ? placeholder
        : Image.asset(
            assetPath,
            width: width,
            height: height,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            cacheWidth: width.isFinite ? (width * 3).round() : null,
            // if the path is wrong, the icon is shown instead of crashing
            errorBuilder: (context, error, stackTrace) => placeholder,
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(circle ? 999 : radius),
      child: content,
    );
  }
}

// One nice-looking confirm dialog used everywhere (update, discard, delete)
// Returns true if the user pressed the confirm button.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  String cancelText = 'Cancel',
  IconData icon = Icons.help_outline,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: Center(
          child: ImagePlaceholder(
            width: 64,
            height: 64,
            radius: 18, // smooth, rounded corners
            icon: icon,
            iconSize: 32,
          ),
        ),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(message, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(cancelText),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmText),
          ),
        ],
      );
    },
  );
  return result == true;
}

// Dialog that tells the user what Notefy is
Future<void> showInfoDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      final muted = mutedColorOf(dialogContext);

      Widget infoRow(IconData icon, String text) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: scheme.secondary),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
            ],
          ),
        );
      }

      return AlertDialog(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Center(
          child: ImagePlaceholder(
            width: 64,
            height: 64,
            radius: 18, // smooth, rounded corners
            iconSize: 36,
          ),
        ),
        title: const Text(
          'Notefy',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  'Version 1.0.0 · Portfolio Demo',
                  style: TextStyle(color: muted),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'A simple notes app. Write a title and a description, and '
                'Notefy saves each note as a text file on your phone.',
                style: TextStyle(height: 1.4),
              ),
              const SizedBox(height: 16),
              infoRow(Icons.edit_note, 'Create, read, edit and delete notes'),
              infoRow(Icons.star_outline, 'Star and pin important notes'),
              infoRow(
                Icons.grid_view,
                'Sort notes and switch between list and grid',
              ),
              infoRow(Icons.restore, 'Recover deleted notes within 30 days'),
              infoRow(
                Icons.download_outlined,
                'Back up, restore, share and export notes',
              ),
              infoRow(Icons.search, 'Search by title or description'),
              infoRow(Icons.palette_outlined, 'Light and dark mode'),
              infoRow(Icons.folder_outlined, "Saved on your phone"),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Got it'),
          ),
        ],
      );
    },
  );
}

// Clear notifications when navigating between full pages, not dialogs.
final pageSnackBarKey = GlobalKey<ScaffoldMessengerState>();
final pageSnackBarObserver = _PageSnackBarObserver();

void clearPageSnackBars(BuildContext context) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.clearSnackBars();
  messenger?.removeCurrentSnackBar();
}

class _PageSnackBarObserver extends NavigatorObserver {
  void _clear() {
    final messenger = pageSnackBarKey.currentState;
    messenger?.clearSnackBars();
    messenger?.removeCurrentSnackBar();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && previousRoute != null) _clear();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _clear();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is PageRoute || oldRoute is PageRoute) _clear();
  }
}
