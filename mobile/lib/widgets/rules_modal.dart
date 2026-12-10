import 'package:material_ui/material_ui.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

/// Opens the variant-aware German LAMA rules dialog (`frontend/src/components/RulesModal.tsx`).
Future<void> showRulesModal(
  BuildContext context, {
  GameVariant initialVariant = GameVariant.classic,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => RulesModalDialog(initialVariant: initialVariant),
  );
}

class RulesModalDialog extends StatefulWidget {
  const RulesModalDialog({
    super.key,
    this.initialVariant = GameVariant.classic,
  });

  final GameVariant initialVariant;

  @override
  State<RulesModalDialog> createState() => _RulesModalDialogState();
}

class _RulesModalDialogState extends State<RulesModalDialog> {
  late GameVariant _selectedVariant;

  @override
  void initState() {
    super.initState();
    _selectedVariant = widget.initialVariant;
  }

  @override
  Widget build(BuildContext context) {
    final isParty = _selectedVariant == GameVariant.party;
    final isCrazy = _selectedVariant == GameVariant.crazy;
    final hasPartyBase = isParty || isCrazy;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      backgroundColor: LamaColors.slate900,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: LamaColors.slate700),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.help_outline_rounded,
                    color: LamaColors.amber400,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'LAMA Spielregeln',
                      style: TextStyle(
                        color: LamaColors.amber400,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('close-rules-icon-button'),
                    tooltip: 'Regeln schließen',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: LamaColors.slate300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Variant Switcher Tabs inside RulesModal
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _VariantTabChip(
                    label: '🦙 Klassik',
                    selected: _selectedVariant == GameVariant.classic,
                    accentColor: LamaColors.amber400,
                    onTap: () => setState(
                      () => _selectedVariant = GameVariant.classic,
                    ),
                  ),
                  _VariantTabChip(
                    label: '🎉 Party',
                    selected: _selectedVariant == GameVariant.party,
                    accentColor: LamaColors.pink400,
                    onTap: () =>
                        setState(() => _selectedVariant = GameVariant.party),
                  ),
                  _VariantTabChip(
                    label: '🦙✨ Crazy',
                    selected: _selectedVariant == GameVariant.crazy,
                    accentColor: LamaColors.yellow300,
                    onTap: () =>
                        setState(() => _selectedVariant = GameVariant.crazy),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isCrazy
                    ? 'CRAZY EDITION – GOLDENES LAMA & AKTIONSKARTEN'
                    : isParty
                        ? 'PARTY EDITION – PLUSKARTEN, PINKES LAMA & 20ER-CHIPS'
                        : 'KLASSIK – ZAHLEN 1–6 & LAMA',
                style: const TextStyle(
                  color: LamaColors.slate400,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                  letterSpacing: 0.7,
                ),
              ),
              const Divider(color: LamaColors.slate800, height: 20),

              // Scrollable rule sections
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _RuleSection(
                        title: '🎯 Das Prinzip: Leg alle Minuspunkte ab!',
                        body:
                            'Ziel ist es, so schnell wie möglich alle Handkarten loszuwerden, um möglichst wenige Minuspunkte zu kassieren.',
                      ),
                      const SizedBox(height: 12),
                      _RuleSection(
                        title:
                            '🎴 Spiel-Utensilien (${isCrazy ? 'Crazy' : isParty ? 'Party' : 'Klassik'})',
                        bullets: isCrazy
                            ? const [
                                '65 Karten: je 7× Zahlen 1–6, 6× Pluskarten (1+ bis 6+), 7× Lama, 1× pinkes Lama (Joker), 1× goldenes Lama (Joker + Reset, 30 Pkt.), 2× Skip, 4× Zieh 2 & 2× Gift.',
                                'Chips: weiß (1), schwarz (10), pink (20) – Tausch: 10× weiß → 1× schwarz, 2× schwarz → 1× pink.',
                              ]
                            : isParty
                                ? const [
                                    '56 Karten: je 7× Zahlen 1–6, 6× Pluskarten (1+ bis 6+), 7× Lama, 1× pinkes Lama (Joker).',
                                    'Chips: weiß (1), schwarz (10), pink (20) – Tausch: 10× weiß → 1× schwarz, 2× schwarz → 1× pink.',
                                  ]
                                : const [
                                    '56 Karten: je 8× Zahlen 1–6 sowie 8× Lama.',
                                    '70 Chips: 50× weiß (1), 20× schwarz (10) – 10× weiß → 1× schwarz tauschbar.',
                                  ],
                      ),
                      const SizedBox(height: 12),
                      _RuleSection(
                        title: '🃏 Deine 3 Zug-Optionen',
                        bullets: [
                          'Karte ablegen: Gleicher Wert oder genau +1 (z. B. 3 auf 3 oder 4 auf 3). Auf eine 6 darf 6 oder Lama; auf ein Lama darf Lama oder 1 gelegt werden.'
                              '${hasPartyBase ? ' Pinkes Lama (PL) passt als Joker auf jede Karte; darauf darf Lama oder 1 (auch 1+) folgen. Pluskarten (z. B. 3+) geben sofort einen Extra-Zug!' : ''}'
                              '${isCrazy ? ' Goldenes Lama (GL) sowie Skip, Zieh 2 und Gift sind immer legbar und erlauben als oberste Karte jede beliebige Folgekarte (Reset).' : ''}',
                          'Karte nachziehen: 1 Karte vom Nachziehstapel ziehen (Zug endet sofort). Ist der Stapel leer, darf nicht gezogen werden.',
                          'Aussteigen (Passen): Handkarten verdeckt ablegen. Für dich ist dieser Durchgang beendet.',
                        ],
                      ),
                      const SizedBox(height: 12),
                      _RuleSection(
                        title: '⚡ Solo-Endspurt',
                        body:
                            'Sind alle anderen Mitspieler ausgestiegen, spielst du alleine weiter. Du darfst nicht mehr nachziehen und jeden Kartenwert im Solo-Endspurt nur noch 1× ablegen!'
                            '${hasPartyBase ? ' Pluskarten zählen im Solo wie ihr Basiswert, PL/GL zählen zur Lama-Gruppe.' : ''}'
                            '${isCrazy ? ' Zieh 2 verpufft im Solo-Endspurt.' : ''}',
                      ),
                      const SizedBox(height: 12),
                      _RuleSection(
                        title: '🔢 Abrechnung (Einmaligkeitsprinzip)',
                        body:
                            'Jeder Kartenwert auf der Resthand zählt nur einmal als Minuspunkte (z. B. drei 4er = 4 Minuspunkte). Lamas zählen 10 Minuspunkte.'
                            '${hasPartyBase ? ' Ist ein pinkes Lama dabei, zählt die Lama-Gruppe 20 Punkte. Pluskarten zählen als ihr Basiswert.' : ''}'
                            '${isCrazy ? ' Mit goldenem Lama zählt die Lama-Gruppe 30 Punkte (nur höchste Stufe: GL 30 > PL 20 > L 10). Skip, Zieh 2 und Gift zählen 0 Punkte.' : ''}',
                      ),
                      const SizedBox(height: 12),
                      _RuleSection(
                        title: '🌟 Chip-Bonus & Spielende',
                        body:
                            'Wer die letzte Handkarte ablegt, beendet den Durchgang sofort und darf einen beliebigen eigenen Chip'
                            '${hasPartyBase ? ' (weiß 1, schwarz 10 oder pink 20!)' : ' (weiß 1 oder schwarz 10!)'} zurückgeben. '
                            'Sobald jemand 40 oder mehr Minuspunkte erreicht, endet die Partie – wer am wenigsten Punkte hat, gewinnt!',
                      ),
                      if (isParty) ...[
                        const SizedBox(height: 12),
                        const _RuleSection(
                          title: '🎉 Party Edition Highlights',
                          accentColor: LamaColors.pink300,
                          bullets: [
                            'Pluskarte (1+ bis 6+): nach dem Ablegen bist du sofort noch einmal am Zug.',
                            'Pinkes Lama (PL): Joker beim Ablegen, zählt in der Abrechnung 20 Punkte für die Lama-Gruppe.',
                            'Pinke 20er-Chips: 2 schwarze 10er können jederzeit gegen 1 pinken 20er getauscht werden.',
                          ],
                        ),
                      ],
                      if (isCrazy) ...[
                        const SizedBox(height: 12),
                        const _RuleSection(
                          title: '🦙✨ Crazy Edition Highlights',
                          accentColor: LamaColors.yellow300,
                          bullets: [
                            'Goldenes Lama (GL): Joker auf jede Karte + Reset für die nächste Karte (30 Minuspunkte in der Resthand).',
                            'Skip (⛔): der nächste aktive Spieler wird übersprungen.',
                            'Zieh 2 (+2): der nächste aktive Spieler zieht bis zu 2 Karten und setzt aus.',
                            'Gift (🎁): deine höchste Handkarte wandert automatisch an den aktiven Spieler mit den wenigsten Karten.',
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  key: const Key('close-rules-button'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LamaColors.slate800,
                    foregroundColor: LamaColors.slate100,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Verstanden',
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

class _VariantTabChip extends StatelessWidget {
  const _VariantTabChip({
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withAlpha(45)
              : LamaColors.slate950.withAlpha(160),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? accentColor : LamaColors.slate700,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? accentColor : LamaColors.slate400,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _RuleSection extends StatelessWidget {
  const _RuleSection({
    required this.title,
    this.body,
    this.bullets,
    this.accentColor = LamaColors.slate100,
  });

  final String title;
  final String? body;
  final List<String>? bullets;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 4),
        if (body != null)
          Text(
            body!,
            style: const TextStyle(
              color: LamaColors.slate300,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        if (bullets != null)
          for (final item in bullets!)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(
                      color: LamaColors.amber400,
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: LamaColors.slate300,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
