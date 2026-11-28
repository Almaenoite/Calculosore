import 'package:flutter/material.dart';
import '../models/grid_state.dart';
import '../services/auth_service.dart';

class SavedCalculationsDialog extends StatefulWidget {
  final GridState gridState;

  const SavedCalculationsDialog({
    Key? key,
    required this.gridState,
  }) : super(key: key);

  static Future<void> show(BuildContext context, GridState gridState) {
    return showDialog<void>(
      context: context,
      builder: (_) => SavedCalculationsDialog(gridState: gridState),
    );
  }

  @override
  State<SavedCalculationsDialog> createState() =>
      _SavedCalculationsDialogState();
}

class _SavedCalculationsDialogState extends State<SavedCalculationsDialog> {
  final AuthService _auth = AuthService.instance;
  late final TextEditingController _titleController;
  List<SavedCalculation> _items = [];
  bool _loading = true;
  bool _saving = false;
  String? _feedback;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    final defaultTitle = widget.gridState.isEmpty
        ? ''
        : widget.gridState.previewSummary;
    _titleController = TextEditingController(text: defaultTitle);
    _loadItems();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() => _loading = true);
    final list = await _auth.listSavedCalculations();
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  Future<void> _handleSave() async {
    if (widget.gridState.isEmpty) {
      setState(() {
        _feedback = 'Posez d’abord un calcul sur la grille avant d’enregistrer.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _saving = true;
      _feedback = null;
    });

    final res = await _auth.saveCalculation(
      title: _titleController.text,
      preview: widget.gridState.previewSummary,
      gridData: widget.gridState.toJson(),
    );

    if (!mounted) return;
    setState(() {
      _saving = false;
      _feedback = res.ok ? res.message : res.error;
      _isError = !res.ok;
    });

    if (res.ok) {
      await _loadItems();
    }
  }

  Future<void> _handleDelete(SavedCalculation item) async {
    final res = await _auth.deleteCalculation(item.id);
    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _items.removeWhere((e) => e.id == item.id);
        _feedback = 'Calcul supprimé.';
        _isError = false;
      });
    } else {
      setState(() {
        _feedback = res.error;
        _isError = true;
      });
    }
  }

  void _handleOpen(SavedCalculation item) {
    widget.gridState.loadFromJson(item.gridData);
    Navigator.pop(context);
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y à ${hh}h$mm';
  }

  @override
  Widget build(BuildContext context) {
    final bool canSave = !widget.gridState.isEmpty;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // En-tête
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.bookmark_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mes calculs enregistrés',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        Text(
                          'Enregistrez vos exercices et rechargez-les en 1 clic',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Zone Enregistrer le calcul actuel
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enregistrer le calcul en cours',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _titleController,
                            enabled: canSave && !_saving,
                            decoration: InputDecoration(
                              hintText: canSave
                                  ? 'Nom du calcul (ex: Addition CE2)'
                                  : 'La grille est vide',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: canSave && !_saving ? _handleSave : null,
                          icon: const Icon(Icons.save_rounded, size: 18),
                          label: const Text('Enregistrer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (_feedback != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _isError
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isError
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFF6EE7B7),
                    ),
                  ),
                  child: Text(
                    _feedback!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _isError
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF065F46),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // Liste des calculs enregistrés
              Flexible(
                child: _loading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : _items.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.folder_open_rounded,
                                    size: 40,
                                    color: Colors.blueGrey.shade300,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Aucun calcul enregistré pour le moment.',
                                    style: TextStyle(
                                      color: Colors.blueGrey.shade500,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: _items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1E3A8A),
                                            ),
                                          ),
                                          if (item.preview.isNotEmpty)
                                            Text(
                                              item.preview,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: Color(0xFF334155),
                                              ),
                                            ),
                                          Text(
                                            _formatDate(item.updatedAt),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => _handleOpen(item),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF1E3A8A),
                                        side: const BorderSide(
                                          color: Color(0xFF1E3A8A),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      child: const Text(
                                        'Ouvrir',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Supprimer',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.redAccent,
                                        size: 20,
                                      ),
                                      onPressed: () => _handleDelete(item),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
