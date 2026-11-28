import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/grid_state.dart';
import '../widgets/math_cell.dart';
import '../widgets/carry_pouch.dart';
import '../widgets/account_subscription_dialog.dart';
import '../widgets/saved_calculations_dialog.dart';
import '../services/auth_service.dart';
import '../services/verifier_service.dart';

class GridScreen extends StatefulWidget {
  const GridScreen({Key? key}) : super(key: key);

  @override
  State<GridScreen> createState() => _GridScreenState();
}

class _GridScreenState extends State<GridScreen> with WidgetsBindingObserver {
  final GridState _gridState = GridState();
  final AuthService _authService = AuthService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _gridState.addListener(_onStateChanged);
    _authService.addListener(_onStateChanged);

    // Sur le Web, afficher un message de confirmation si l'utilisateur revient de Stripe Checkout
    if (kIsWeb) {
      final checkoutStatus = Uri.base.queryParameters['checkout'];
      if (checkoutStatus == 'success') {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await _authService.refreshSubscription();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Merci ! Votre abonnement Pass Éducatif Pro est maintenant actif sur toutes vos applications.',
              ),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gridState.removeListener(_onStateChanged);
    _authService.removeListener(_onStateChanged);
    _gridState.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Actualiser automatiquement l'abonnement au retour du navigateur (Stripe Checkout)
    if (state == AppLifecycleState.resumed && _authService.isSignedIn) {
      _authService.refreshSubscription();
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _openSubscriptionDialog({String? lockedFeature}) {
    AccountSubscriptionDialog.show(context, lockedFeature: lockedFeature);
  }

  void _verify() {
    if (!_authService.isPro) {
      _openSubscriptionDialog(
        lockedFeature: 'Vérification automatique des calculs',
      );
      return;
    }
    VerifierService.verify(context, _gridState);
  }

  void _openSavedCalculations() {
    if (!_authService.isPro) {
      _openSubscriptionDialog(
        lockedFeature: 'Enregistrement des calculs',
      );
      return;
    }
    SavedCalculationsDialog.show(context, _gridState);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight: 80,
        leadingWidth: 100,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Image.asset('assets/logo.png', fit: BoxFit.contain),
        ),
        title: const Text('Calculosore'),
        actions: [
          // Bouton Compte Google / Abonnement Pro
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: _buildAccountButton(),
          ),
          const SizedBox(width: 8),
          // Bouton Enregistrer / Mes calculs (Pro)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: OutlinedButton.icon(
              onPressed: _openSavedCalculations,
              icon: Icon(
                _authService.isPro
                    ? Icons.bookmark_rounded
                    : Icons.lock_rounded,
                size: 18,
              ),
              label: const Text(
                'Calculs',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _authService.isPro
                    ? const Color(0xFF1E3A8A)
                    : const Color(0xFF64748B),
                backgroundColor: Colors.white.withOpacity(0.85),
                side: BorderSide(
                  color: _authService.isPro
                      ? const Color(0xFF1E3A8A)
                      : const Color(0xFFCBD5E1),
                  width: 1.5,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Bouton Vérifier (Pro)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: ElevatedButton.icon(
              onPressed: _verify,
              icon: Icon(
                _authService.isPro
                    ? Icons.check_circle_rounded
                    : Icons.lock_rounded,
                size: 18,
              ),
              label: const Text('Vérifier', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _authService.isPro
                    ? const Color(0xFF10B981)
                    : const Color(0xFF64748B),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Bouton Effacer
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded, color: Color(0xFF1E3A8A)),
            onPressed: () => _gridState.reset(),
            tooltip: 'Tout effacer',
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFF1F5F9),
              const Color(0xFFE2E8F0),
              const Color(0xFFF1F5F9).withOpacity(0.8),
            ],
          ),
        ),
        child: Stack(
          children: [
            InteractiveViewer(
              constrained: false,
              boundaryMargin: const EdgeInsets.all(500),
              minScale: 0.4,
              maxScale: 2.5,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: screenSize.width,
                  minHeight: screenSize.height,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(100.0), // Plus d'espace pour le confort
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(_gridState.rows, (rowIndex) {
                          final bool isLineRow = _gridState.cells[rowIndex].any((c) => c.isLine);

                          // Calculer les colonnes utilisées par le calcul (pour la barre auto)
                          int minCol = _gridState.cols;
                          int maxCol = -1;
                          if (isLineRow) {
                            for (int r = 0; r < _gridState.rows; r++) {
                              if (r == rowIndex) continue;
                              if (_gridState.cells[r].any((c) => c.isLine)) continue;
                              for (int c = 0; c < _gridState.cols; c++) {
                                final val = _gridState.cells[r][c].text.trim();
                                if (val.isNotEmpty) {
                                  if (c < minCol) minCol = c;
                                  if (c > maxCol) maxCol = c;
                                }
                              }
                            }
                          }

                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(_gridState.cols, (colIndex) {
                              final bool hasCalcBounds = maxCol >= minCol;
                              final bool showAutoLine = isLineRow &&
                                  (hasCalcBounds
                                      ? (colIndex >= minCol && colIndex <= maxCol)
                                      : _gridState.cells[rowIndex][colIndex].isLine);
                              return RepaintBoundary(
                                child: MathCell(
                                  key: ValueKey(_gridState.cells[rowIndex][colIndex]),
                                  cell: _gridState.cells[rowIndex][colIndex],
                                  textColor: _gridState.getCellColor(rowIndex, colIndex),
                                  isLineRow: isLineRow,
                                  showAutoLine: showAutoLine,
                                  onChanged: (value) => _gridState.updateCell(rowIndex, colIndex, value),
                                  onLeftCarryChanged: (value) => _gridState.updateCarry(rowIndex, colIndex, true, value),
                                  onRightCarryChanged: (value) => _gridState.updateCarry(rowIndex, colIndex, false, value),
                                  onClearLineRow: () => _gridState.clearLineRow(rowIndex),
                                ),
                              );
                            }),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Bourse à retenue sur le côté droit (une seule retenue à la fois)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: CarryPouch(
                  value: _gridState.sideCarry,
                  onChanged: _gridState.updateSideCarry,
                ),
              ),
            ),
            // Légende discrète des couleurs et commandes
            IgnorePointer(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blueGrey.withOpacity(0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildLegendDot('Milliers', GridState.thousandColor),
                        _buildLegendDot('Centaines', GridState.hundredColor),
                        _buildLegendDot('Dizaines', GridState.tenColor),
                        _buildLegendDot('Unités', GridState.unitColor),
                        _buildLegendDot('Autres', GridState.defaultColor),
                        Text(
                          'Clic : défiler  •  Appui long : choisir',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blueGrey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountButton() {
    final user = _authService.user;
    final isPro = _authService.isPro;

    if (user == null) {
      return OutlinedButton.icon(
        onPressed: () => _openSubscriptionDialog(),
        icon: const Icon(Icons.account_circle_outlined, size: 19),
        label: const Text(
          'Connexion / Pro',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1E3A8A),
          backgroundColor: Colors.white.withOpacity(0.85),
          side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
      );
    }

    return OutlinedButton(
      onPressed: () => _openSubscriptionDialog(),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF1E3A8A),
        backgroundColor: Colors.white.withOpacity(0.9),
        side: BorderSide(
          color: isPro ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
          width: 1.5,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: const Color(0xFF1E3A8A),
            backgroundImage:
                user.avatarUrl.isNotEmpty ? NetworkImage(user.avatarUrl) : null,
            child: user.avatarUrl.isEmpty
                ? Text(
                    user.initials,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: isPro ? const Color(0xFF10B981) : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isPro ? 'PRO ★' : 'Passer Pro',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isPro ? Colors.white : const Color(0xFFB45309),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: color == GridState.thousandColor
                ? Border.all(color: const Color(0x55713F12), width: 0.8)
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
      ],
    );
  }
}
