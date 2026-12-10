import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the Version & Changelog modal (`AGENTS.md` §6.18, `VersionInfoModal.tsx`).
Future<void> showVersionInfoModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => const VersionInfoModalDialog(),
  );
}

/// Launches the official LAMA GitHub Changelog in an external browser,
/// falling back to copying the URL to clipboard if launching fails.
Future<void> openLamaChangelog(BuildContext context) async {
  final uri = Uri.parse(kLamaChangelogUrl);
  try {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      await Clipboard.setData(const ClipboardData(text: kLamaChangelogUrl));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Changelog-Link in die Zwischenablage kopiert.'),
        ),
      );
    }
  } catch (_) {
    await Clipboard.setData(const ClipboardData(text: kLamaChangelogUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Changelog-Link in die Zwischenablage kopiert.'),
      ),
    );
  }
}

class VersionInfoModalDialog extends StatelessWidget {
  const VersionInfoModalDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: LamaColors.slate900,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: LamaColors.slate700),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: LamaColors.amber400,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Über L.A.M.A.',
                      style: TextStyle(
                        color: LamaColors.amber400,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Version schließen',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: LamaColors.slate300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  const Text(
                    'Version',
                    style: TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: LamaColors.amber500.withAlpha(45),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: LamaColors.amber400.withAlpha(130),
                      ),
                    ),
                    child: const Text(
                      'v$kLamaAppVersion',
                      style: TextStyle(
                        color: LamaColors.amber300,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'L.A.M.A. – Leg alle Minuspunkte ab! Echtzeit-Kartenspiel für 2–6 Spieler (Online-Multiplayer & Offline gegen KI-Bots).',
                style: TextStyle(
                  color: LamaColors.slate300,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                key: const Key('changelog-link-button'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => openLamaChangelog(context),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: LamaColors.slate950.withAlpha(170),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LamaColors.slate700),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Changelog auf GitHub ansehen',
                          style: TextStyle(
                            color: LamaColors.amber300,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            decoration: TextDecoration.underline,
                            decorationColor: LamaColors.amber400,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 17,
                        color: LamaColors.amber300,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Öffnet im Browser. Dort findest du alle Änderungen je Version.',
                style: TextStyle(
                  color: LamaColors.slate500,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LamaColors.slate800,
                    foregroundColor: LamaColors.slate100,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Schließen',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
