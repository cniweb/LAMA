import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/network/lama_network.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

/// Opens the Server-Einstellungen bottom sheet allowing quick selection of
/// Android Emulator (`10.0.2.2:8787`), iOS Simulator (`localhost:8787`),
/// or custom HTTPS Cloudflare Worker URLs.
Future<String?> showServerSettingsSheet(
  BuildContext context, {
  required ServerConfigStore configStore,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: LamaColors.slate900,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => ServerSettingsSheet(configStore: configStore),
  );
}

class ServerSettingsSheet extends StatefulWidget {
  const ServerSettingsSheet({
    super.key,
    required this.configStore,
  });

  final ServerConfigStore configStore;

  @override
  State<ServerSettingsSheet> createState() => _ServerSettingsSheetState();
}

class _ServerSettingsSheetState extends State<ServerSettingsSheet> {
  late final TextEditingController _urlController;
  String? _validationError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: widget.configStore.serverBaseUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _applyPreset(String url) {
    HapticFeedback.selectionClick();
    setState(() {
      _urlController.text = url;
      _validationError = null;
    });
  }

  Future<void> _save() async {
    final raw = _urlController.text.trim();
    final normalized =
        raw.isEmpty ? '' : ServerConfigStore.normalizeServerUrl(raw);
    final parsed = Uri.tryParse(normalized);
    if (normalized.isEmpty ||
        parsed == null ||
        !(parsed.scheme == 'http' || parsed.scheme == 'https') ||
        parsed.host.isEmpty) {
      setState(() {
        _validationError =
            'Bitte eine gültige http:// oder https:// Server-URL eingeben.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });
    await widget.configStore.setServerBaseUrl(normalized);
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    Navigator.of(context).pop(widget.configStore.serverBaseUrl);
  }

  IconData _iconForPreset(ServerPreset preset) {
    final lower = preset.url.toLowerCase();
    if (lower.contains('10.0.2.2')) return Icons.phone_android_rounded;
    if (lower.contains('localhost')) return Icons.phone_iphone_rounded;
    return Icons.cloud_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final presets = ServerConfigStore.serverPresets;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: LamaColors.slate700,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.dns_rounded,
                  color: LamaColors.amber400,
                  size: 22,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Server-Einstellungen',
                    style: TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Schließen',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: LamaColors.slate400,
                  ),
                ),
              ],
            ),
            const Text(
              'Wähle einen Schnell-Preset oder gib deine Cloudflare Worker HTTPS-URL ein:',
              style: TextStyle(
                color: LamaColors.slate400,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 14),

            for (int i = 0; i < presets.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _PresetTile(
                key: Key('server-preset-$i'),
                icon: _iconForPreset(presets[i]),
                title: presets[i].label,
                subtitle: presets[i].url,
                selected: ServerConfigStore.normalizeServerUrl(
                      _urlController.text,
                    ) ==
                    presets[i].url,
                onTap: () => _applyPreset(presets[i].url),
              ),
            ],

            const SizedBox(height: 16),
            const Text(
              'SERVER-URL (HTTP / HTTPS)',
              style: TextStyle(
                color: LamaColors.slate400,
                fontWeight: FontWeight.w800,
                fontSize: 11,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('server-url-input'),
              controller: _urlController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: const TextStyle(
                color: LamaColors.slate100,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
              decoration: InputDecoration(
                hintText: 'https://lama-online.<account>.workers.dev',
                errorText: _validationError,
                prefixIcon: const Icon(
                  Icons.link_rounded,
                  color: LamaColors.slate400,
                ),
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                key: const Key('save-server-url-button'),
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: LamaColors.emerald500,
                  foregroundColor: LamaColors.slate950,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_rounded, size: 20),
                label: const Text(
                  'Server speichern',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? LamaColors.emerald500.withAlpha(35)
              : LamaColors.slate950.withAlpha(155),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? LamaColors.emerald400 : LamaColors.slate800,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? LamaColors.emerald400 : LamaColors.slate400,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: LamaColors.slate400,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: LamaColors.emerald400,
              ),
          ],
        ),
      ),
    );
  }
}
