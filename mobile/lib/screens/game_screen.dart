import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/lobby_view.dart';
import 'package:lama_mobile/widgets/opponent_strip.dart';
import 'package:lama_mobile/widgets/player_hand_area.dart';
import 'package:lama_mobile/widgets/round_summary_dialog.dart';
import 'package:lama_mobile/widgets/rules_modal.dart';
import 'package:lama_mobile/widgets/table_center.dart';
import 'package:lama_mobile/widgets/version_info_modal.dart';
import 'package:share_plus/share_plus.dart';

/// Active Room screen hosting Lobby, In-Round gameplay, and Round Summary / Game Over overlays.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.controller,
    this.fallbackRoomCode,
    this.initialVariant = GameVariant.classic,
    this.ownsController = true,
  });

  final GameSessionController controller;
  final String? fallbackRoomCode;
  final GameVariant initialVariant;
  final bool ownsController;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _wasMyTurn = false;
  DateTime? _lastSeenNotificationTime;
  GameNotification? _visibleNotification;
  Timer? _notificationTimer;
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    _wasMyTurn = widget.controller.roomState?.myPlayer.isTurn ?? false;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    if (widget.ownsController) {
      widget.controller.dispose();
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final state = widget.controller.roomState;
    final isNowMyTurn = state?.myPlayer.isTurn ?? false;
    if (isNowMyTurn && !_wasMyTurn && state?.phase == GamePhase.inRound) {
      HapticFeedback.mediumImpact();
    }
    _wasMyTurn = isNowMyTurn;

    final notif = widget.controller.latestNotification;
    if (notif != null && notif.timestamp != _lastSeenNotificationTime) {
      _lastSeenNotificationTime = notif.timestamp;
      _notificationTimer?.cancel();
      _visibleNotification = notif;
      _notificationTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) {
          setState(() => _visibleNotification = null);
        }
      });
    }

    setState(() {});
  }

  Future<void> _shareOrCopyInvite(ClientRoomView? state) async {
    final code = state?.roomCode ?? widget.fallbackRoomCode ?? '';
    final invite = widget.controller.shareableInviteText ??
        'Komm in meinen LAMA-Raum $code! Code: $code';
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: invite));
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: invite,
          subject: 'L.A.M.A. – Raum $code',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Einladung für Raum $code kopiert!')),
      );
    }
  }

  Future<void> _confirmAndLeave() async {
    if (_isLeaving) return;
    final phase = widget.controller.roomState?.phase;
    if (phase == GamePhase.inRound) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: LamaColors.slate900,
          title: const Text(
            'Partie verlassen?',
            style: TextStyle(
              color: LamaColors.amber400,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: const Text(
            'Der Durchgang läuft noch. Möchtest du den Raum wirklich verlassen?',
            style: TextStyle(color: LamaColors.slate300),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(
                'Weiterspielen',
                style: TextStyle(
                  color: LamaColors.slate300,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm-leave-button'),
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: LamaColors.rose600,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Verlassen',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    _isLeaving = true;
    await widget.controller.leaveRoom();
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  String _liveAnnouncement(ClientRoomView? state) {
    if (_visibleNotification != null) {
      return _visibleNotification!.text;
    }
    if (state == null) {
      return 'Verbinde mit Spielraum...';
    }
    if (state.phase == GamePhase.lobby) {
      return 'Spiellobby geöffnet.';
    }
    if (state.pendingChipDiscardPlayerId == state.myPlayer.id) {
      return 'Runde gewonnen! Wähle einen Bonus-Chip zur Rückgabe.';
    }
    if (state.phase == GamePhase.roundSummary) {
      return 'Durchgang ${state.roundNumber} beendet.';
    }
    if (state.phase == GamePhase.gameOver) {
      return 'Spiel beendet!';
    }
    if (state.myPlayer.isTurn) {
      return 'Du bist am Zug!';
    }
    final activeOpp =
        state.opponents.where((opp) => opp.isTurn).firstOrNull;
    if (activeOpp != null) {
      return '${activeOpp.name} ist am Zug!';
    }
    return 'Warte auf Mitspieler...';
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = controller.roomState;
    final activeVariant = state?.variant ?? widget.initialVariant;
    final errorMessage = controller.errorMessage;

    return PopScope(
      canPop: state?.phase != GamePhase.inRound,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmAndLeave();
        }
      },
      child: Scaffold(
        body: FeltTableBackground(
          child: Column(
            children: [
              // Responsive Top Header (`AGENTS.md` §6.16)
              _GameHeader(
                roomCode: state?.roomCode ?? widget.fallbackRoomCode ?? '----',
                roundNumber: state?.roundNumber ?? 0,
                variant: activeVariant,
                isOfflineMode: controller.isOfflineMode,
                isConnected: controller.isConnected,
                isConnecting: controller.isConnecting,
                onShareInvite: controller.isOfflineMode
                    ? null
                    : () => _shareOrCopyInvite(state),
                onOpenVersionInfo: () => showVersionInfoModal(context),
                onOpenRules: () => showRulesModal(
                  context,
                  initialVariant: activeVariant,
                ),
                onLeaveRoom: _confirmAndLeave,
              ),

              // Accessibility screen-reader live region (`AGENTS.md` §6.13)
              Semantics(
                liveRegion: true,
                label: _liveAnnouncement(state),
                child: const SizedBox.shrink(),
              ),

              // Main content + floating banners + modal overlays
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SafeArea(
                        top: false,
                        child: _buildBody(state, controller),
                      ),
                    ),

                    // Floating Notification / Error banners
                    if (errorMessage != null || _visibleNotification != null)
                      Positioned(
                        top: 8,
                        left: 12,
                        right: 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (errorMessage != null)
                              _FloatingBanner(
                                key: const Key('error-banner'),
                                text: errorMessage,
                                background: LamaColors.rose600,
                                borderColor: LamaColors.rose300,
                                foreground: Colors.white,
                                icon: Icons.error_outline_rounded,
                                onDismiss: controller.clearError,
                              ),
                            if (errorMessage != null &&
                                _visibleNotification != null)
                              const SizedBox(height: 6),
                            if (_visibleNotification != null)
                              _FloatingBanner(
                                key: const Key('notification-banner'),
                                text: _visibleNotification!.text,
                                background: LamaColors.slate900.withAlpha(240),
                                borderColor: switch (_visibleNotification!.tone) {
                                  NotificationTone.success =>
                                    LamaColors.emerald400,
                                  NotificationTone.alert => LamaColors.rose400,
                                  NotificationTone.info => LamaColors.amber400,
                                },
                                foreground: switch (_visibleNotification!.tone) {
                                  NotificationTone.success =>
                                    LamaColors.emerald300,
                                  NotificationTone.alert => LamaColors.rose300,
                                  NotificationTone.info => LamaColors.amber300,
                                },
                                icon: switch (_visibleNotification!.tone) {
                                  NotificationTone.success =>
                                    Icons.celebration_rounded,
                                  NotificationTone.alert =>
                                    Icons.warning_amber_rounded,
                                  NotificationTone.info =>
                                    Icons.notifications_active_rounded,
                                },
                              ),
                          ],
                        ),
                      ),

                    // Round Summary / Bonus Chip Return / Game Over modal overlay
                    if (state != null)
                      Positioned.fill(
                        child: RoundSummaryOverlay(
                          state: state,
                          onDiscardChip: (chip) =>
                              unawaited(controller.discardChip(chip)),
                          onNextRound: () => unawaited(controller.nextRound()),
                          onNewGame: () => unawaited(controller.newGame()),
                          onLeaveRoom: _confirmAndLeave,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    ClientRoomView? state,
    GameSessionController controller,
  ) {
    if (state == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: LamaColors.amber400,
              ),
              const SizedBox(height: 16),
              Text(
                controller.isConnecting
                    ? 'Verbinde mit Raum ${widget.fallbackRoomCode ?? ''}...'
                    : 'Warte auf Spielzustand...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: LamaColors.slate300,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state.phase == GamePhase.lobby) {
      return Center(
        child: LobbyView(
          state: state,
          isOfflineMode: controller.isOfflineMode,
          shareableInviteText: controller.shareableInviteText,
          onStartGame: () => unawaited(controller.startGame()),
        ),
      );
    }

    final hasPinkChips = state.variant == GameVariant.party ||
        state.variant == GameVariant.crazy;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OpponentStrip(opponents: state.opponents),
          Expanded(
            child: TableCenter(
              topDiscardCard: state.topDiscardCard,
              discardPileCount: state.discardPileCount,
              drawPileCount: state.drawPileCount,
              isMyTurn: state.myPlayer.isTurn,
              canDraw: state.myPlayer.canDraw,
              isSoloEndspurt: state.isSoloEndspurt,
              soloDiscardedValues: state.soloDiscardedValues,
              onDrawCard: () => unawaited(controller.drawCard()),
            ),
          ),
          PlayerHandArea(
            hand: state.myPlayer.hand,
            chips: state.myPlayer.chips,
            totalScore: state.myPlayer.totalScore,
            status: state.myPlayer.status,
            isTurn: state.myPlayer.isTurn,
            validPlays: state.myPlayer.validPlays,
            canDraw: state.myPlayer.canDraw,
            canFold: state.myPlayer.canFold,
            hasPinkChips: hasPinkChips,
            onPlayCard: (card) => unawaited(controller.playCard(card)),
            onDrawCard: () => unawaited(controller.drawCard()),
            onFold: () => unawaited(controller.fold()),
            onExchangeChips: (from) =>
                unawaited(controller.exchangeChips(from: from)),
          ),
        ],
      ),
    );
  }
}

class _GameHeader extends StatelessWidget {
  const _GameHeader({
    required this.roomCode,
    required this.roundNumber,
    required this.variant,
    required this.isOfflineMode,
    required this.isConnected,
    required this.isConnecting,
    required this.onShareInvite,
    required this.onOpenVersionInfo,
    required this.onOpenRules,
    required this.onLeaveRoom,
  });

  final String roomCode;
  final int roundNumber;
  final GameVariant variant;
  final bool isOfflineMode;
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback? onShareInvite;
  final VoidCallback onOpenVersionInfo;
  final VoidCallback onOpenRules;
  final VoidCallback onLeaveRoom;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 430;
    final btnSize = compact ? 32.0 : 40.0;

    final statusColor = isOfflineMode || isConnected
        ? LamaColors.emerald400
        : isConnecting
            ? LamaColors.amber400
            : LamaColors.rose400;

    final statusTooltip = isOfflineMode
        ? 'Offline gegen KI-Bots'
        : isConnected
            ? 'Online verbunden'
            : isConnecting
                ? 'Verbindungsaufbau...'
                : 'Verbindung getrennt';

    return Container(
      decoration: BoxDecoration(
        color: LamaColors.slate950.withAlpha(215),
        border: const Border(
          bottom: BorderSide(color: LamaColors.slate800),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 16,
            vertical: compact ? 7 : 9,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left info area (`Expanded` + `Wrap` per `AGENTS.md` §6.16)
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('🦙', style: TextStyle(fontSize: 18)),
                    if (isOfflineMode)
                      Container(
                        key: const Key('header-offline-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: LamaColors.emerald500.withAlpha(40),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: LamaColors.emerald400.withAlpha(130),
                          ),
                        ),
                        child: const Text(
                          'OFFLINE',
                          style: TextStyle(
                            color: LamaColors.emerald300,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            letterSpacing: 0.7,
                          ),
                        ),
                      )
                    else
                      Text(
                        'Raum: $roomCode',
                        key: const Key('header-room-code'),
                        style: TextStyle(
                          color: LamaColors.amber400,
                          fontWeight: FontWeight.w900,
                          fontSize: compact ? 13.5 : 15,
                          letterSpacing: 0.5,
                        ),
                      ),
                    if (roundNumber > 0)
                      Container(
                        key: const Key('round-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LamaColors.slate800,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Durchgang $roundNumber',
                          style: const TextStyle(
                            color: LamaColors.slate200,
                            fontWeight: FontWeight.w800,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    if (variant == GameVariant.party)
                      Container(
                        key: const Key('variant-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LamaColors.pink500.withAlpha(45),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: LamaColors.pink400.withAlpha(130),
                          ),
                        ),
                        child: const Text(
                          '🎉 Party',
                          style: TextStyle(
                            color: LamaColors.pink300,
                            fontWeight: FontWeight.w800,
                            fontSize: 10.5,
                          ),
                        ),
                      )
                    else if (variant == GameVariant.crazy)
                      Container(
                        key: const Key('variant-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LamaColors.amber400.withAlpha(45),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: LamaColors.yellow500.withAlpha(140),
                          ),
                        ),
                        child: const Text(
                          '🦙✨ Crazy',
                          style: TextStyle(
                            color: LamaColors.yellow300,
                            fontWeight: FontWeight.w800,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Right compact icon bar (§6.16)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: statusTooltip,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            key: const Key('connection-status-dot'),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: statusColor.withAlpha(140),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          if (screenWidth >= 560) ...[
                            const SizedBox(width: 5),
                            Text(
                              isOfflineMode
                                  ? 'KI-Modus'
                                  : isConnected
                                      ? 'Online'
                                      : 'Getrennt',
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (onShareInvite != null) ...[
                    const SizedBox(width: 4),
                    _HeaderIconBtn(
                      key: const Key('header-share-button'),
                      icon: Icons.ios_share_rounded,
                      tooltip: 'Einladung teilen / kopieren',
                      size: btnSize,
                      onTap: onShareInvite!,
                    ),
                  ],
                  const SizedBox(width: 4),
                  _HeaderIconBtn(
                    key: const Key('version-info-button'),
                    icon: Icons.info_outline_rounded,
                    tooltip: 'Version & Changelog',
                    size: btnSize,
                    onTap: onOpenVersionInfo,
                  ),
                  const SizedBox(width: 4),
                  _HeaderIconBtn(
                    key: const Key('rules-button'),
                    icon: Icons.help_outline_rounded,
                    tooltip: 'Spielregeln',
                    size: btnSize,
                    onTap: onOpenRules,
                  ),
                  const SizedBox(width: 4),
                  _HeaderIconBtn(
                    key: const Key('leave-room-button'),
                    icon: Icons.logout_rounded,
                    tooltip: 'Raum verlassen',
                    size: btnSize,
                    background: LamaColors.rose950.withAlpha(170),
                    borderColor: LamaColors.rose500.withAlpha(95),
                    foreground: LamaColors.rose300,
                    onTap: onLeaveRoom,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  const _HeaderIconBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.size,
    required this.onTap,
    this.background = LamaColors.slate800,
    this.foreground = LamaColors.slate200,
    this.borderColor,
  });

  final IconData icon;
  final String tooltip;
  final double size;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: borderColor != null
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: borderColor!),
                  )
                : null,
            child: Icon(
              icon,
              size: size <= 32 ? 16.5 : 19,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingBanner extends StatelessWidget {
  const _FloatingBanner({
    super.key,
    required this.text,
    required this.background,
    required this.borderColor,
    required this.foreground,
    required this.icon,
    this.onDismiss,
  });

  final String text;
  final Color background;
  final Color borderColor;
  final Color foreground;
  final IconData icon;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor.withAlpha(170)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(120),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: foreground),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  text,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
              if (onDismiss != null) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: onDismiss,
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: foreground,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
