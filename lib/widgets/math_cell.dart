import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/cell_data.dart';
import '../models/grid_state.dart';

const double kCellWidth = 72; // Un peu plus large pour être plus "smooth"
const double kCarryHeight = 24;
const double kMainHeight = 56;
const double kCellHeight = kCarryHeight + 1 + kMainHeight;
const double kLineRowHeight = 18;

class MathCell extends StatelessWidget {
  final CellData cell;
  final Color textColor;
  final bool isLineRow;
  final bool showAutoLine;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onLeftCarryChanged;
  final ValueChanged<String> onRightCarryChanged;
  final VoidCallback? onClearLineRow;

  static const List<String> _digits = [
    '0',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
  ];
  static const List<String> _carryDigits = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '0',
  ];
  static const List<String> _symbols = ['+', '-', 'x', ','];

  const MathCell({
    Key? key,
    required this.cell,
    required this.textColor,
    required this.onChanged,
    required this.onLeftCarryChanged,
    required this.onRightCarryChanged,
    this.onClearLineRow,
    this.isLineRow = false,
    this.showAutoLine = false,
  }) : super(key: key);

  String _nextMainValue() {
    final text = cell.text;
    // Si le chiffre est barré (ex: '/5' ou '/54'), on fait défiler le nouveau chiffre
    if (cell.isCrossedOut && cell.crossedDigit.isNotEmpty) {
      final currentNew = cell.newDigit;
      if (currentNew.isEmpty) return '/${cell.crossedDigit}0';
      final idx = _digits.indexOf(currentNew);
      if (idx == -1) return '/${cell.crossedDigit}0';
      if (idx == _digits.length - 1) return '/${cell.crossedDigit}';
      return '/${cell.crossedDigit}${_digits[idx + 1]}';
    }
    // Si c'est un symbole, on fait défiler les symboles puis vide
    final symIdx = _symbols.indexOf(text);
    if (symIdx != -1) {
      if (symIdx == _symbols.length - 1) return '';
      return _symbols[symIdx + 1];
    }
    // Chiffres : vide -> 0 -> 1 -> ... -> 9 -> vide
    if (text.isEmpty) return '0';
    final idx = _digits.indexOf(text);
    if (idx == -1) return '0';
    if (idx == _digits.length - 1) return '';
    return _digits[idx + 1];
  }

  String _nextCarryValue(String text) {
    final bool isCrossed = text.startsWith('/') && text.length >= 2;
    if (isCrossed) {
      final String crossed = text[1];
      final String currentNew = text.length > 2 ? text.substring(2) : '';
      if (currentNew.isEmpty) return '/${crossed}1';
      final idx = _carryDigits.indexOf(currentNew);
      if (idx == -1) return '/${crossed}1';
      if (idx == _carryDigits.length - 1) return '/$crossed';
      return '/$crossed${_carryDigits[idx + 1]}';
    }
    if (text.isEmpty) return '1';
    final idx = _carryDigits.indexOf(text);
    if (idx == -1) return '1';
    if (idx == _carryDigits.length - 1) return '';
    return _carryDigits[idx + 1];
  }

  void _handleMainTap() {
    HapticFeedback.selectionClick();
    onChanged(_nextMainValue());
  }

  void _handleCarryTap(bool isLeft) {
    HapticFeedback.selectionClick();
    final current = isLeft ? cell.topLeftCarry : cell.topRightCarry;
    final next = _nextCarryValue(current);
    if (isLeft) {
      onLeftCarryChanged(next);
    } else {
      onRightCarryChanged(next);
    }
  }

  Future<void> _showMainPicker(BuildContext context) async {
    HapticFeedback.mediumImpact();
    String currentText = cell.text;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final bool isCrossed =
                currentText.startsWith('/') && currentText.length >= 2;
            final String crossedDigit = isCrossed ? currentText[1] : '';
            final String newDigit =
                isCrossed && currentText.length >= 3 ? currentText.substring(2) : '';
            final bool isSingleDigit = !isCrossed && _digits.contains(currentText);

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // En-tête
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isCrossed
                                  ? 'Chiffre $crossedDigit barré : nouveau ?'
                                  : 'Choisir un chiffre',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E3A8A),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Grille des chiffres 0 à 9 (2 lignes de 5)
                      _buildDigitRow(
                        digits: _digits.sublist(0, 5),
                        selected: isCrossed ? newDigit : currentText,
                        onSelect: (d) {
                          final value = isCrossed ? '/$crossedDigit$d' : d;
                          onChanged(value);
                          Navigator.pop(dialogContext);
                        },
                      ),
                      const SizedBox(height: 8),
                      _buildDigitRow(
                        digits: _digits.sublist(5, 10),
                        selected: isCrossed ? newDigit : currentText,
                        onSelect: (d) {
                          final value = isCrossed ? '/$crossedDigit$d' : d;
                          onChanged(value);
                          Navigator.pop(dialogContext);
                        },
                      ),
                      if (!isCrossed) ...[
                        const SizedBox(height: 12),
                        // Symboles et barre d'opération
                        Row(
                          children: [
                            ..._symbols.map((sym) {
                              final bool isSelected = currentText == sym;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                                  child: _buildPickerChip(
                                    label: sym,
                                    isSelected: isSelected,
                                    onTap: () {
                                      onChanged(sym);
                                      Navigator.pop(dialogContext);
                                    },
                                  ),
                                ),
                              );
                            }),
                            Expanded(
                              flex: 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                                child: _buildPickerChip(
                                  label: '___',
                                  isSelected: cell.isLine,
                                  isWide: true,
                                  onTap: () {
                                    onChanged('_');
                                    Navigator.pop(dialogContext);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (currentText.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (isSingleDigit)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    currentText = '/$currentText';
                                    onChanged(currentText);
                                    setDialogState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.strikethrough_s_rounded,
                                    size: 18,
                                  ),
                                  label: Text('Barrer $currentText'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    side: const BorderSide(
                                      color: Colors.redAccent,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            if (isCrossed)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    onChanged(crossedDigit);
                                    Navigator.pop(dialogContext);
                                  },
                                  icon: const Icon(
                                    Icons.undo_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Débarrer'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF1E3A8A),
                                    side: const BorderSide(
                                      color: Color(0xFF1E3A8A),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            if (isSingleDigit || isCrossed)
                              const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  onChanged('');
                                  Navigator.pop(dialogContext);
                                },
                                icon: const Icon(
                                  Icons.backspace_outlined,
                                  size: 18,
                                ),
                                label: const Text('Effacer'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.blueGrey.shade700,
                                  side: BorderSide(
                                    color: Colors.blueGrey.shade300,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showCarryPicker(BuildContext context, bool isLeft) async {
    HapticFeedback.mediumImpact();
    String currentText = isLeft ? cell.topLeftCarry : cell.topRightCarry;
    final ValueChanged<String> onCarryChanged =
        isLeft ? onLeftCarryChanged : onRightCarryChanged;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final bool isCrossed =
                currentText.startsWith('/') && currentText.length >= 2;
            final String crossedDigit = isCrossed ? currentText[1] : '';
            final String newDigit =
                isCrossed && currentText.length >= 3 ? currentText.substring(2) : '';
            final bool isSingleDigit = !isCrossed && _digits.contains(currentText);

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isCrossed
                                  ? 'Retenue $crossedDigit barrée : nouvelle ?'
                                  : (isLeft ? 'Retenue gauche' : 'Retenue droite'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E3A8A),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildDigitRow(
                        digits: _digits.sublist(0, 5),
                        selected: isCrossed ? newDigit : currentText,
                        onSelect: (d) {
                          final value = isCrossed ? '/$crossedDigit$d' : d;
                          onCarryChanged(value);
                          Navigator.pop(dialogContext);
                        },
                      ),
                      const SizedBox(height: 8),
                      _buildDigitRow(
                        digits: _digits.sublist(5, 10),
                        selected: isCrossed ? newDigit : currentText,
                        onSelect: (d) {
                          final value = isCrossed ? '/$crossedDigit$d' : d;
                          onCarryChanged(value);
                          Navigator.pop(dialogContext);
                        },
                      ),
                      if (currentText.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (isSingleDigit)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    currentText = '/$currentText';
                                    onCarryChanged(currentText);
                                    setDialogState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.strikethrough_s_rounded,
                                    size: 18,
                                  ),
                                  label: Text('Barrer $currentText'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    side: const BorderSide(
                                      color: Colors.redAccent,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            if (isCrossed)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    onCarryChanged(crossedDigit);
                                    Navigator.pop(dialogContext);
                                  },
                                  icon: const Icon(
                                    Icons.undo_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Débarrer'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF1E3A8A),
                                    side: const BorderSide(
                                      color: Color(0xFF1E3A8A),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            if (isSingleDigit || isCrossed)
                              const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  onCarryChanged('');
                                  Navigator.pop(dialogContext);
                                },
                                icon: const Icon(
                                  Icons.backspace_outlined,
                                  size: 18,
                                ),
                                label: const Text('Effacer'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.blueGrey.shade700,
                                  side: BorderSide(
                                    color: Colors.blueGrey.shade300,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showLineRowDialog(BuildContext context) async {
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Barre d'opération",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E3A8A),
          ),
        ),
        content: const Text("Voulez-vous supprimer cette barre d'opération ?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (onClearLineRow != null) {
                onClearLineRow!();
              } else {
                onChanged('');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  Widget _buildDigitRow({
    required List<String> digits,
    required String selected,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      children: digits.map((d) {
        final bool isSelected = selected == d;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox(
              height: 48,
              child: Material(
                color:
                    isSelected ? const Color(0xFF1E3A8A) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelect(d),
                  child: Center(
                    child: Text(
                      d,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color:
                            isSelected ? Colors.white : const Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPickerChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    bool isWide = false,
  }) {
    return SizedBox(
      height: 42,
      child: Material(
        color: isSelected ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isWide ? 13 : 20,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLineRow) {
      return SizedBox(
        width: kCellWidth + 2,
        height: kLineRowHeight,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showLineRowDialog(context),
            onLongPress: () => _showLineRowDialog(context),
            onSecondaryTap: () => _showLineRowDialog(context),
            child: Center(
              child: showAutoLine
                  ? Container(
                      height: 4,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1E3A8A),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    final bool isCrossedOut = cell.isCrossedOut;
    final String crossedDigit = cell.crossedDigit;
    final String newDigit = cell.newDigit;
    final String plainText = cell.text;

    final List<Shadow>? digitShadows = textColor == GridState.thousandColor
        ? const [
            Shadow(
              color: Color(0x55713F12),
              blurRadius: 1.5,
              offset: Offset(0, 0.8),
            ),
          ]
        : null;

    return Container(
      width: kCellWidth,
      height: kCellHeight,
      margin: const EdgeInsets.all(1), // Petit espacement entre les cases
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.blueGrey.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Zone de retenues
          SizedBox(
            height: kCarryHeight,
            child: Row(
              children: [
                Expanded(child: _buildCarryBox(context, cell.topLeftCarry, true)),
                Container(width: 1, color: const Color(0xFFE2E8F0)),
                Expanded(child: _buildCarryBox(context, cell.topRightCarry, false)),
              ],
            ),
          ),
          Container(height: 1.5, color: const Color(0xFFE2E8F0)),
          // Zone chiffre principal
          Expanded(
            child: Material(
              color: Colors.white,
              child: InkWell(
                onTap: _handleMainTap,
                onLongPress: () => _showMainPicker(context),
                onSecondaryTap: () => _showMainPicker(context),
                child: Center(
                  child: isCrossedOut
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              crossedDigit,
                              style: TextStyle(
                                fontSize: newDigit.isNotEmpty ? 22 : 32,
                                decoration: TextDecoration.lineThrough,
                                decorationColor: textColor == GridState.tenColor
                                    ? Colors.black87
                                    : Colors.redAccent,
                                decorationThickness: 3,
                                color: textColor.withOpacity(0.55),
                                fontWeight: FontWeight.bold,
                                shadows: digitShadows,
                              ),
                            ),
                            if (newDigit.isNotEmpty) ...[
                              const SizedBox(width: 4),
                              Text(
                                newDigit,
                                style: TextStyle(
                                  fontSize: 28,
                                  color: textColor,
                                  fontWeight: FontWeight.bold,
                                  shadows: digitShadows,
                                ),
                              ),
                            ],
                          ],
                        )
                      : Text(
                          plainText,
                          style: TextStyle(
                            fontSize: 32,
                            color: textColor,
                            fontWeight: FontWeight.bold,
                            shadows: digitShadows,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarryBox(BuildContext context, String text, bool isLeft) {
    final bool isCrossed = text.startsWith('/') && text.length >= 2;
    final String displayCrossed = isCrossed ? text[1] : '';
    final String displayNew =
        isCrossed ? (text.length > 2 ? text.substring(2) : '') : text;

    return Material(
      color: const Color(0xFFF8FAFC),
      child: InkWell(
        onTap: () => _handleCarryTap(isLeft),
        onLongPress: () => _showCarryPicker(context, isLeft),
        onSecondaryTap: () => _showCarryPicker(context, isLeft),
        child: Center(
          child: isCrossed
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      displayCrossed,
                      style: const TextStyle(
                        fontSize: 11,
                        decoration: TextDecoration.lineThrough,
                        decorationColor: Colors.redAccent,
                        decorationThickness: 2,
                        color: Colors.redAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (displayNew.isNotEmpty) ...[
                      const SizedBox(width: 2),
                      Text(
                        displayNew,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                )
              : Text(
                  text,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ),
    );
  }
}
