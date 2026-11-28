import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CarryPouch extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  static const List<String> _cycleDigits = [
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

  static const List<String> _pickerDigits = [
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

  const CarryPouch({
    Key? key,
    required this.value,
    required this.onChanged,
  }) : super(key: key);

  String _nextValue() {
    if (value.isEmpty) return '1';
    final idx = _cycleDigits.indexOf(value);
    if (idx == -1) return '1';
    if (idx == _cycleDigits.length - 1) return '';
    return _cycleDigits[idx + 1];
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    onChanged(_nextValue());
  }

  void _handleDoubleTap() {
    if (value.isEmpty) return;
    HapticFeedback.lightImpact();
    onChanged('');
  }

  Future<void> _showPicker(BuildContext context) async {
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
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
                      const Expanded(
                        child: Text(
                          'Bourse à retenue',
                          style: TextStyle(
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
                    digits: _pickerDigits.sublist(0, 5),
                    onSelect: (d) {
                      onChanged(d);
                      Navigator.pop(dialogContext);
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildDigitRow(
                    digits: _pickerDigits.sublist(5, 10),
                    onSelect: (d) {
                      onChanged(d);
                      Navigator.pop(dialogContext);
                    },
                  ),
                  if (value.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          onChanged('');
                          Navigator.pop(dialogContext);
                        },
                        icon: const Icon(Icons.backspace_outlined, size: 18),
                        label: const Text('Supprimer la retenue'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDigitRow({
    required List<String> digits,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      children: digits.map((d) {
        final bool isSelected = value == d;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox(
              height: 48,
              child: Material(
                color: isSelected
                    ? const Color(0xFF10B981)
                    : const Color(0xFFF1F5F9),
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

  @override
  Widget build(BuildContext context) {
    final bool hasValue = value.isNotEmpty;

    return Container(
      width: 112,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hasValue
              ? const Color(0xFF10B981).withOpacity(0.6)
              : const Color(0xFFE2E8F0),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blueGrey.withOpacity(0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 16,
                color: hasValue
                    ? const Color(0xFF10B981)
                    : const Color(0xFF1E3A8A),
              ),
              const SizedBox(width: 5),
              const Text(
                'Retenue',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Tooltip(
            message: hasValue
                ? 'Clic : changer • Double clic : supprimer • Appui long : choisir'
                : 'Clic : ajouter • Appui long : choisir',
            child: SizedBox(
              width: 72,
              height: 72,
              child: Material(
                color: hasValue
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _handleTap,
                  onDoubleTap: _handleDoubleTap,
                  onLongPress: () => _showPicker(context),
                  onSecondaryTap: () => _showPicker(context),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: hasValue
                            ? const Color(0xFF10B981)
                            : const Color(0xFFCBD5E1),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: hasValue
                          ? Text(
                              value,
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E3A8A),
                              ),
                            )
                          : Icon(
                              Icons.add_rounded,
                              size: 28,
                              color: Colors.blueGrey.shade300,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasValue ? '2× clic : effacer' : 'Appui long : choisir',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.blueGrey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
