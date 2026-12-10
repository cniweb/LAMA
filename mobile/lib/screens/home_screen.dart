import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/engine/lama_engine.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/network/lama_network.dart';
import 'package:lama_mobile/screens/game_screen.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/rules_modal.dart';
import 'package:lama_mobile/widgets/server_settings_sheet.dart';
import 'package:lama_mobile/widgets/version_info_modal.dart';

enum PlayMode { offlineBots, onlineMultiplayer }

/// Main welcome & match setup screen for L.A.M.A. (Online Multiplayer & Offline AI Bots).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.configStore,
    this.initialRoomCode,
    this.initialMode,
  });

  final ServerConfigStore? configStore;
  final String? initialRoomCode;
  final PlayMode? initialMode;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ServerConfigStore? _configStore;
  late final TextEditingController _nameController;
  late final TextEditingController _joinController;
  GameVariant _variant = GameVariant.classic;
  late PlayMode _selectedMode;
  int _botCount = 2;
  bool _isCreatingOnlineRoom = false;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    _configStore = widget.configStore;
    final savedName = _configStore?.playerName ?? '';
    _nameController = TextEditingController(
      text: savedName.trim().isNotEmpty ? savedName.trim() : 'Alex',
    );
    _joinController = TextEditingController(
      text: widget.initialRoomCode ?? '',
    );
    _selectedMode = widget.initialMode ??
        (widget.initialRoomCode != null
            ? PlayMode.onlineMultiplayer
            : PlayMode.onlineMultiplayer);

    if (_configStore == null) {
      _loadConfigStore();
    }
  }

  Future<void> _loadConfigStore() async {
    try {
      final loaded = await ServerConfigStore.load();
      if (!mounted) return;
      setState(() {
        _configStore = loaded;
        if (loaded.playerName.trim().isNotEmpty) {
          _nameController.text = loaded.playerName.trim();
        }
      });
    } catch (_) {
      // Safe fallback in isolated widget tests without SharedPreferences mock.
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _joinController.dispose();
    super.dispose();
  }

  String get _effectivePlayerName {
    final trimmed = _nameController.text.trim();
    return trimmed.isEmpty ? 'Spieler' : trimmed;
  }

  void _onPlayerNameChanged(String value) {
    setState(() => _statusError = null);
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      unawaited(_configStore?.setPlayerName(trimmed));
    }
  }

  String get _currentServerUrl =>
      _configStore?.serverBaseUrl ?? ServerConfigStore.defaultServerBaseUrl();

  Future<void> _openServerSettings() async {
    var store = _configStore;
    if (store == null) {
      store = await ServerConfigStore.load();
      if (!mounted) return;
      setState(() => _configStore = store);
    }
    await showServerSettingsSheet(context, configStore: store);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleCreateOnlineRoom() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _statusError = 'Bitte gib zuerst deinen Spielernamen ein.');
      return;
    }

    setState(() {
      _isCreatingOnlineRoom = true;
      _statusError = null;
    });
    HapticFeedback.mediumImpact();

    try {
      final store = _configStore ?? await ServerConfigStore.load();
      _configStore = store;
      final playerName = _effectivePlayerName;
      await store.setPlayerName(playerName);

      final apiClient = LamaApiClient(baseUrl: store.serverBaseUrl);
      final roomCode = await apiClient.createRoom(variant: _variant);
      if (!mounted) return;

      final controller = OnlineGameController(
        serverBaseUrl: store.serverBaseUrl,
        roomCode: roomCode,
        playerName: playerName,
        sessionId: store.sessionId,
        variant: _variant,
      );
      unawaited(controller.connect());

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(
            controller: controller,
            fallbackRoomCode: roomCode,
            initialVariant: _variant,
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _statusError = err.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isCreatingOnlineRoom = false);
      }
    }
  }

  Future<void> _handleJoinOnlineRoom() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _statusError = 'Bitte gib zuerst deinen Spielernamen ein.');
      return;
    }

    final parsedCode = parseRoomCodeFromInput(_joinController.text);
    if (parsedCode == null) {
      setState(() {
        _statusError =
            'Bitte einen gültigen 4-stelligen Raum-Code oder Einladungslink eingeben.';
      });
      return;
    }

    setState(() => _statusError = null);
    HapticFeedback.mediumImpact();

    final store = _configStore ?? await ServerConfigStore.load();
    _configStore = store;
    final playerName = _effectivePlayerName;
    await store.setPlayerName(playerName);
    if (!mounted) return;

    final controller = OnlineGameController(
      serverBaseUrl: store.serverBaseUrl,
      roomCode: parsedCode,
      playerName: playerName,
      sessionId: store.sessionId,
      variant: _variant,
    );
    unawaited(controller.connect());

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          controller: controller,
          fallbackRoomCode: parsedCode,
          initialVariant: _variant,
        ),
      ),
    );
  }

  Future<void> _handleStartOfflineGame() async {
    HapticFeedback.mediumImpact();
    final playerName = _effectivePlayerName;
    if (_configStore != null) {
      unawaited(_configStore!.setPlayerName(playerName));
    }

    final controller = OfflineBotGameController(
      playerName: playerName,
      variant: _variant,
      botCount: _botCount,
    );

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          controller: controller,
          fallbackRoomCode: 'OFFLINE',
          initialVariant: _variant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FeltTableBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTabletWide = constraints.maxWidth >= 860;
              final compactPadding = constraints.maxWidth < 360 ? 12.0 : 20.0;

              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth < 360 ? 10 : 16,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTabletWide ? 940 : 500,
                    ),
                    child: Container(
                      padding: EdgeInsets.all(compactPadding),
                      decoration: BoxDecoration(
                        color: LamaColors.slate900.withAlpha(242),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: LamaColors.slate800),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(135),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // LAMA Branding Header
                          const Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text('🦙', style: TextStyle(fontSize: 34)),
                              Text(
                                'L.A.M.A.',
                                style: TextStyle(
                                  color: LamaColors.amber400,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 30,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '🦙 L.A.M.A. – Leg alle Minuspunkte ab!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: LamaColors.slate300,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Player Name & Variant Selector
                          _buildIdentityAndVariantSection(constraints.maxWidth),

                          if (_statusError != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: LamaColors.rose950.withAlpha(200),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: LamaColors.rose500.withAlpha(140),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    size: 18,
                                    color: LamaColors.rose300,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _statusError!,
                                      style: const TextStyle(
                                        color: LamaColors.rose300,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Mode selector / dual cards on tablet
                          if (isTabletWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildOnlineCard()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildOfflineCard()),
                              ],
                            )
                          else ...[
                            _buildModeSelector(constraints.maxWidth),
                            const SizedBox(height: 14),
                            if (_selectedMode == PlayMode.onlineMultiplayer)
                              _buildOnlineCard()
                            else
                              _buildOfflineCard(),
                          ],

                          const SizedBox(height: 18),

                          // Rules & Version Footer (`AGENTS.md` §6.18)
                          _buildFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityAndVariantSection(double maxWidth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'DEIN SPIELERNAME',
          style: TextStyle(
            color: LamaColors.slate400,
            fontWeight: FontWeight.w800,
            fontSize: 11,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('player-name-input'),
          controller: _nameController,
          maxLength: 16,
          textInputAction: TextInputAction.done,
          onChanged: _onPlayerNameChanged,
          style: const TextStyle(
            color: LamaColors.slate100,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
          decoration: const InputDecoration(
            hintText: 'z. B. Alex',
            counterText: '',
            prefixIcon: Icon(
              Icons.person_outline_rounded,
              color: LamaColors.slate400,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'SPIELVARIANTE',
          style: TextStyle(
            color: LamaColors.slate400,
            fontWeight: FontWeight.w800,
            fontSize: 11,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _VariantOptionButton(
                key: const Key('variant-option-classic'),
                label: 'Klassik',
                emoji: '🦙',
                selected: _variant == GameVariant.classic,
                activeBg: LamaColors.amber400.withAlpha(45),
                activeBorder: LamaColors.amber400,
                activeText: LamaColors.amber300,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _variant = GameVariant.classic);
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _VariantOptionButton(
                key: const Key('variant-option-party'),
                label: '🎉 Party',
                selected: _variant == GameVariant.party,
                activeBg: LamaColors.pink500.withAlpha(45),
                activeBorder: LamaColors.pink400,
                activeText: LamaColors.pink300,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _variant = GameVariant.party);
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _VariantOptionButton(
                key: const Key('variant-option-crazy'),
                label: '🦙✨ Crazy',
                selected: _variant == GameVariant.crazy,
                activeBg: LamaColors.amber400.withAlpha(55),
                activeBorder: LamaColors.yellow500,
                activeText: LamaColors.yellow300,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _variant = GameVariant.crazy);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          switch (_variant) {
            GameVariant.classic =>
              'Klassisch mit Zahlen 1–6, Lamas (10 Pkt.) sowie weißen & schwarzen Chips.',
            GameVariant.party =>
              'Mit Pluskarten (Extra-Zug!), pinkem Lama-Joker und pinken 20er-Chips.',
            GameVariant.crazy =>
              'Party-Mix plus goldenes Lama (Joker + Reset, 30 Pkt.) & Aktionskarten (Skip, Zieh 2, Gift).',
          },
          style: TextStyle(
            color: switch (_variant) {
              GameVariant.classic => LamaColors.slate400,
              GameVariant.party => LamaColors.pink300,
              GameVariant.crazy => LamaColors.yellow300,
            },
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildModeSelector(double maxWidth) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: LamaColors.slate950,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LamaColors.slate800),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeSegmentButton(
              key: const Key('mode-selector-online'),
              icon: Icons.public_rounded,
              label: 'Online-Multiplayer',
              selected: _selectedMode == PlayMode.onlineMultiplayer,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedMode = PlayMode.onlineMultiplayer);
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeSegmentButton(
              key: const Key('mode-selector-offline'),
              icon: Icons.smart_toy_rounded,
              label: 'Offline gegen KI-Bots',
              selected: _selectedMode == PlayMode.offlineBots,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedMode = PlayMode.offlineBots);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnlineCard() {
    final detectedCode = parseRoomCodeFromInput(_joinController.text);
    final serverHost = Uri.tryParse(_currentServerUrl)?.authority ??
        _currentServerUrl;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LamaColors.slate950.withAlpha(145),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LamaColors.slate800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.public_rounded,
                    size: 18,
                    color: LamaColors.emerald400,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Online-Multiplayer',
                    style: TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              InkWell(
                key: const Key('server-settings-button'),
                borderRadius: BorderRadius.circular(999),
                onTap: _openServerSettings,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: LamaColors.slate800,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: LamaColors.slate700),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.settings_ethernet_rounded,
                        size: 13,
                        color: LamaColors.amber400,
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          serverHost,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: LamaColors.slate300,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Create Room Button
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              key: const Key('create-online-room-button'),
              onPressed:
                  _isCreatingOnlineRoom ? null : _handleCreateOnlineRoom,
              style: ElevatedButton.styleFrom(
                backgroundColor: LamaColors.emerald500,
                foregroundColor: LamaColors.slate950,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isCreatingOnlineRoom
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: LamaColors.slate950,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 19),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _isCreatingOnlineRoom
                      ? 'Erstelle Raum...'
                      : 'Neues Spiel erstellen',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(child: Divider(color: LamaColors.slate800)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'ODER BEITRETEN',
                  style: TextStyle(
                    color: LamaColors.slate500,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Expanded(child: Divider(color: LamaColors.slate800)),
            ],
          ),
          const SizedBox(height: 10),

          // Room Code or Invite Link input
          TextField(
            key: const Key('join-room-input'),
            controller: _joinController,
            maxLength: 200,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() => _statusError = null),
            onSubmitted: (_) => _handleJoinOnlineRoom(),
            style: const TextStyle(
              color: LamaColors.slate100,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              letterSpacing: 1.0,
            ),
            decoration: InputDecoration(
              hintText: 'Code (z. B. LAMA) oder Link',
              counterText: '',
              suffixIcon: detectedCode != null
                  ? Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: LamaColors.emerald500.withAlpha(45),
                        side: BorderSide(
                          color: LamaColors.emerald400.withAlpha(130),
                        ),
                        label: Text(
                          detectedCode,
                          style: const TextStyle(
                            color: LamaColors.emerald300,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              key: const Key('join-online-room-button'),
              onPressed: detectedCode != null ? _handleJoinOnlineRoom : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: LamaColors.slate800,
                disabledBackgroundColor: LamaColors.slate800.withAlpha(110),
                foregroundColor: LamaColors.slate100,
                disabledForegroundColor: LamaColors.slate500,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text(
                'Raum beitreten',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LamaColors.slate950.withAlpha(145),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LamaColors.slate800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.smart_toy_rounded,
                size: 19,
                color: LamaColors.amber400,
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Offline gegen KI-Bots',
                  style: TextStyle(
                    color: LamaColors.slate100,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Spiele jederzeit 100 % offline gegen 1 bis 5 taktische KI-Gegner.',
            style: TextStyle(
              color: LamaColors.slate400,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),

          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              const Text(
                'ANZAHL KI-GEGNER',
                style: TextStyle(
                  color: LamaColors.slate400,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 0.7,
                ),
              ),
              Text(
                '$_botCount ${_botCount == 1 ? 'KI-Gegner' : 'KI-Gegner'} (${_botCount + 1} Spieler)',
                style: const TextStyle(
                  color: LamaColors.amber300,
                  fontWeight: FontWeight.w900,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Quick number buttons 1..5
          Row(
            children: [
              for (int count = 1; count <= 5; count++) ...[
                if (count > 1) const SizedBox(width: 6),
                Expanded(
                  child: InkWell(
                    key: Key('bot-count-$count'),
                    borderRadius: BorderRadius.circular(11),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _botCount = count);
                    },
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _botCount == count
                            ? LamaColors.amber400.withAlpha(48)
                            : LamaColors.slate900,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: _botCount == count
                              ? LamaColors.amber400
                              : LamaColors.slate700,
                          width: _botCount == count ? 1.8 : 1.0,
                        ),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: _botCount == count
                              ? LamaColors.amber300
                              : LamaColors.slate300,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: LamaColors.amber400,
              inactiveTrackColor: LamaColors.slate800,
              thumbColor: LamaColors.amber400,
              overlayColor: LamaColors.amber400.withAlpha(40),
            ),
            child: Slider(
              value: _botCount.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: '$_botCount KI-Gegner',
              onChanged: (val) => setState(() => _botCount = val.round()),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              key: const Key('start-offline-game-button'),
              onPressed: _handleStartOfflineGame,
              style: ElevatedButton.styleFrom(
                backgroundColor: LamaColors.emerald500,
                foregroundColor: LamaColors.slate950,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 4,
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Offline-Spiel starten',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          key: const Key('home-rules-button'),
          onPressed: () => showRulesModal(
            context,
            initialVariant: _variant,
          ),
          style: TextButton.styleFrom(
            foregroundColor: LamaColors.slate300,
            minimumSize: const Size(0, 44),
          ),
          icon: const Icon(
            Icons.help_outline_rounded,
            size: 18,
            color: LamaColors.amber400,
          ),
          label: const Text(
            'Spielregeln',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: LamaColors.slate500,
            ),
            const Text(
              'v$kLamaAppVersion',
              key: Key('home-version-text'),
              style: TextStyle(
                color: LamaColors.slate500,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
            const Text(
              '·',
              style: TextStyle(
                color: LamaColors.slate500,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
            InkWell(
              key: const Key('home-changelog-link'),
              onTap: () => openLamaChangelog(context),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                child: Text(
                  'Changelog',
                  style: TextStyle(
                    color: LamaColors.slate400,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    decoration: TextDecoration.underline,
                    decorationColor: LamaColors.slate500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VariantOptionButton extends StatelessWidget {
  const _VariantOptionButton({
    super.key,
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeBorder,
    required this.activeText,
    required this.onTap,
    this.emoji,
  });

  final String label;
  final String? emoji;
  final bool selected;
  final Color activeBg;
  final Color activeBorder;
  final Color activeText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final displayText = emoji != null ? '$emoji $label' : label;
    return Semantics(
      selected: selected,
      button: true,
      label: displayText,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? activeBg : LamaColors.slate950,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? activeBorder : LamaColors.slate700,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              displayText,
              style: TextStyle(
                color: selected ? activeText : LamaColors.slate400,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeSegmentButton extends StatelessWidget {
  const _ModeSegmentButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? LamaColors.slate800 : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: selected
              ? Border.all(color: LamaColors.amber400.withAlpha(110))
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? LamaColors.amber400 : LamaColors.slate400,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? LamaColors.slate100 : LamaColors.slate400,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
