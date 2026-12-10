import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:share_plus/share_plus.dart';

/// Pre-game Lobby screen matching `frontend/src/components/LobbyView.tsx`.
class LobbyView extends StatefulWidget {
  const LobbyView({
    super.key,
    required this.state,
    required this.isOfflineMode,
    required this.shareableInviteText,
    required this.onStartGame,
  });

  final ClientRoomView state;
  final bool isOfflineMode;
  final String? shareableInviteText;
  final VoidCallback onStartGame;

  @override
  State<LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<LobbyView> {
  bool _copied = false;

  String get _invitePayload =>
      widget.shareableInviteText ??
      'Komm in meinen LAMA-Raum ${widget.state.roomCode}! Code: ${widget.state.roomCode}';

  Future<void> _copyInvite() async {
    await Clipboard.setData(ClipboardData(text: _invitePayload));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  Future<void> _shareInvite() async {
    HapticFeedback.lightImpact();
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: _invitePayload,
          subject: 'L.A.M.A. – Spieleinladung (${widget.state.roomCode})',
        ),
      );
    } catch (_) {
      await _copyInvite();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final totalPlayers = state.opponents.length + 1;
    final canStart = state.isHost && totalPlayers >= 2 && totalPlayers <= 6;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: LamaColors.slate900.withAlpha(235),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: LamaColors.slate800),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(110),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                const Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text('🦙', style: TextStyle(fontSize: 28)),
                    Text(
                      'LAMA Spiellobby',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: LamaColors.amber400,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Variant summary banner
                _buildVariantSummary(state.variant),
                const SizedBox(height: 8),

                Text(
                  widget.isOfflineMode
                      ? 'Offline-Partie gegen clevere KI-Bots – starte, sobald du bereit bist!'
                      : 'Lade deine Freunde ein. Sobald 2–6 Spieler im Raum sind, kann es losgehen!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: LamaColors.slate400,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),

                // Invite / Offline Mode Card
                if (!widget.isOfflineMode)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: LamaColors.slate950.withAlpha(180),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: LamaColors.slate800),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'RAUM-CODE',
                              style: TextStyle(
                                color: LamaColors.slate400,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            SelectableText(
                              state.roomCode,
                              key: const Key('lobby-room-code'),
                              style: const TextStyle(
                                color: LamaColors.emerald400,
                                fontWeight: FontWeight.w900,
                                fontSize: 26,
                                letterSpacing: 3,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _shareInvite,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: LamaColors.emerald500,
                                foregroundColor: LamaColors.slate950,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 17),
                              label: const Text(
                                'Teilen',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _copyInvite,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: LamaColors.slate100,
                                side: const BorderSide(
                                  color: LamaColors.slate700,
                                ),
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: Icon(
                                _copied
                                    ? Icons.check_rounded
                                    : Icons.copy_rounded,
                                size: 17,
                                color: _copied
                                    ? LamaColors.emerald400
                                    : LamaColors.slate200,
                              ),
                              label: Text(
                                _copied ? 'Kopiert!' : 'Kopieren',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: LamaColors.emerald950.withAlpha(140),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: LamaColors.emerald500.withAlpha(110),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.smart_toy_rounded,
                          color: LamaColors.emerald400,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '100 % Offline-Modus – keine Internetverbindung erforderlich.',
                            style: TextStyle(
                              color: LamaColors.emerald300,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 18),

                // Players list header
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.people_alt_rounded,
                          size: 16,
                          color: LamaColors.slate400,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'SPIELER IM RAUM ($totalPlayers/6)',
                          style: const TextStyle(
                            color: LamaColors.slate400,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ],
                    ),
                    if (totalPlayers < 2)
                      const Text(
                        'Mind. 2 Spieler nötig',
                        style: TextStyle(
                          color: LamaColors.amber400,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                // My player row
                _LobbyPlayerRow(
                  name: state.myPlayer.name,
                  isMe: true,
                  isHost: state.isHost,
                  connected: true,
                ),

                // Opponent rows
                for (final opp in state.opponents) ...[
                  const SizedBox(height: 8),
                  _LobbyPlayerRow(
                    name: opp.name,
                    isMe: false,
                    isHost: opp.id == state.hostId,
                    connected: opp.connected,
                  ),
                ],

                const SizedBox(height: 22),

                // Host start button
                if (state.isHost)
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      key: const Key('lobby-start-game-button'),
                      onPressed: canStart
                          ? () {
                              HapticFeedback.mediumImpact();
                              widget.onStartGame();
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LamaColors.emerald500,
                        disabledBackgroundColor: LamaColors.slate800,
                        foregroundColor: LamaColors.slate950,
                        disabledForegroundColor: LamaColors.slate500,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: canStart ? 4 : 0,
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: Text(
                        canStart
                            ? 'Spiel starten'
                            : 'Warte auf Mitspieler (mind. 2)...',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: LamaColors.slate950.withAlpha(140),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: LamaColors.slate800),
                    ),
                    child: const Text(
                      'Warte darauf, dass der Host das Spiel startet...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: LamaColors.slate400,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVariantSummary(GameVariant variant) {
    final (String text, Color bg, Color border, Color fg) = switch (variant) {
      GameVariant.classic => (
          '🦙 Klassik – Zahlen 1–6, Lamas (10 Pkt.) & weiße/schwarze Chips',
          LamaColors.slate800,
          LamaColors.slate700,
          LamaColors.slate200,
        ),
      GameVariant.party => (
          '🎉 Party Edition – Pluskarten (Extra-Zug), pinkes Lama & 20er-Chips!',
          LamaColors.pink500.withAlpha(38),
          LamaColors.pink400.withAlpha(120),
          LamaColors.pink300,
        ),
      GameVariant.crazy => (
          '🦙✨ Crazy Edition – goldenes Lama (30 Pkt.) & Aktionskarten (Skip, Zieh 2, Gift)!',
          LamaColors.amber400.withAlpha(38),
          LamaColors.yellow500.withAlpha(130),
          LamaColors.yellow300,
        ),
    };

    return Container(
      key: const Key('lobby-variant-summary'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _LobbyPlayerRow extends StatelessWidget {
  const _LobbyPlayerRow({
    required this.name,
    required this.isMe,
    required this.isHost,
    required this.connected,
  });

  final String name;
  final bool isMe;
  final bool isHost;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final initial =
        name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : '?';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isMe
            ? LamaColors.emerald950.withAlpha(95)
            : LamaColors.slate950.withAlpha(120),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isMe
              ? LamaColors.emerald500.withAlpha(120)
              : LamaColors.slate800,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isMe ? LamaColors.emerald600 : LamaColors.slate700,
              shape: BoxShape.circle,
            ),
            child: Text(
              initial,
              style: TextStyle(
                color: isMe ? LamaColors.slate950 : LamaColors.slate100,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: LamaColors.slate100,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                if (isMe)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: LamaColors.emerald500.withAlpha(55),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text(
                      'DU',
                      style: TextStyle(
                        color: LamaColors.emerald300,
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                      ),
                    ),
                  ),
                if (!connected)
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 14,
                        color: LamaColors.rose400,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Getrennt',
                        style: TextStyle(
                          color: LamaColors.rose300,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (isHost)
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  size: 16,
                  color: LamaColors.amber400,
                ),
                SizedBox(width: 3),
                Text(
                  'Host',
                  style: TextStyle(
                    color: LamaColors.amber400,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
