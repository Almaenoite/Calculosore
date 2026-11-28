import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/auth_service.dart';

class AccountSubscriptionDialog extends StatefulWidget {
  final String? lockedFeature;

  const AccountSubscriptionDialog({
    Key? key,
    this.lockedFeature,
  }) : super(key: key);

  static Future<void> show(
    BuildContext context, {
    String? lockedFeature,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AccountSubscriptionDialog(lockedFeature: lockedFeature),
    );
  }

  @override
  State<AccountSubscriptionDialog> createState() =>
      _AccountSubscriptionDialogState();
}

class _AccountSubscriptionDialogState extends State<AccountSubscriptionDialog> {
  final AuthService _auth = AuthService.instance;
  final TextEditingController _emailController = TextEditingController();
  bool _busy = false;
  bool _showEmailForm = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _emailController.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
  }

  void _setFeedback({String? message, bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isError = isError;
    });
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final res = await _auth.signInWithGoogle();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      _setFeedback(message: res.error, isError: true);
    } else if (res.message != null) {
      _setFeedback(message: res.message, isError: false);
    }
  }

  Future<void> _handleMagicLink() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final res = await _auth.signInWithMagicLink(_emailController.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      _setFeedback(message: res.error, isError: true);
    } else {
      _setFeedback(message: res.message, isError: false);
    }
  }

  Future<void> _handleCheckout(String billingPeriod) async {
    if (!_auth.isSignedIn && !_auth.isDemoMode) {
      _setFeedback(
        message:
            'Connectez-vous d’abord avec Google ou par e-mail pour lier l’abonnement à votre compte.',
        isError: true,
      );
      return;
    }

    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final res = await _auth.startCheckout(billingPeriod: billingPeriod);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      _setFeedback(message: res.error, isError: true);
    } else if (res.message != null) {
      _setFeedback(message: res.message, isError: false);
    }
  }

  Future<void> _handlePortal() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final res = await _auth.openBillingPortal();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      _setFeedback(message: res.error, isError: true);
    }
  }

  Future<void> _handleRefresh() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    await _auth.refreshSubscription();
    if (!mounted) return;
    setState(() => _busy = false);
    _setFeedback(message: 'Statut de l’abonnement actualisé.', isError: false);
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    return '$d/$m/$y';
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.user;
    final sub = _auth.subscription;
    final isPro = sub.isPro;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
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
                      Icons.workspace_premium_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConfig.suiteName,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        Text(
                          '1 compte Google • 1 abonnement pour toutes vos apps',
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

              if (widget.lockedFeature != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_open_rounded,
                        size: 18,
                        color: Color(0xFFB45309),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '« ${widget.lockedFeature} » fait partie du ${AppConfig.suiteName}.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_auth.isDemoMode) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: Color(0xFF1D4ED8),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Mode aperçu local (clés Supabase à coller dans app_config.dart).',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF1E40AF),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: _busy ? null : () => _auth.toggleDemoPro(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          isPro ? 'Simuler Gratuit' : 'Simuler Pro',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                    _statusMessage!,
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

              const SizedBox(height: 16),

              // Section Compte
              if (user == null)
                _buildSignInCard()
              else
                _buildSignedInCard(user, isPro),

              const SizedBox(height: 16),

              // Section Abonnement unifié
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Abonnement unique multi-applications',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Inclus dans votre abonnement :',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildBenefitRow('Vérification automatique intelligente des calculs'),
                    _buildBenefitRow('Enregistrement et chargement de vos calculs dans le cloud'),
                    _buildBenefitRow(
                      'Accès Pro partagé sur CaméléMots, Calculosore et vos futures apps',
                    ),
                    _buildBenefitRow(
                      'Synchronisé Web, Windows & Mobile (7 jours hors-ligne en classe)',
                    ),
                    const SizedBox(height: 14),
                    if (isPro)
                      _buildActiveSubSection(sub)
                    else
                      _buildPricingButtons(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSignInCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Connexion à votre compte',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E3A8A),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _busy ? null : _handleGoogleSignIn,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1E293B),
              elevation: 0,
              side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Continuer avec Google',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (!_showEmailForm)
            TextButton(
              onPressed: () => setState(() => _showEmailForm = true),
              child: const Text(
                'Ou se connecter avec un lien par e-mail',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: 'votre@email.fr',
                      isDense: true,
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
                ElevatedButton(
                  onPressed: _busy ? null : _handleMagicLink,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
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
                  child: const Text('Envoyer'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSignedInCard(AppUser user, bool isPro) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFF1E3A8A),
            backgroundImage:
                user.avatarUrl.isNotEmpty ? NetworkImage(user.avatarUrl) : null,
            child: user.avatarUrl.isEmpty
                ? Text(
                    user.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isPro
                            ? const Color(0xFF10B981)
                            : const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isPro ? 'PRO' : 'GRATUIT',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: isPro ? Colors.white : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  user.email,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualiser l’abonnement',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _busy ? null : _handleRefresh,
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout_rounded, size: 20, color: Colors.redAccent),
            onPressed: _busy ? null : () => _auth.signOut(),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSubSection(SubscriptionInfo sub) {
    final renewalText = sub.currentPeriodEnd != null
        ? (sub.cancelAtPeriodEnd
            ? 'Actif jusqu’au ${_formatDate(sub.currentPeriodEnd!)}'
            : 'Prochain renouvellement le ${_formatDate(sub.currentPeriodEnd!)}')
        : 'Abonnement actif';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF10B981)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF059669)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppConfig.suiteName} — ${sub.planLabel}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    Text(
                      sub.fromOfflineCache
                          ? '$renewalText (mode hors-ligne)'
                          : renewalText,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : _handlePortal,
          icon: const Icon(Icons.credit_card_rounded, size: 18),
          label: const Text('Gérer mon abonnement / factures (Stripe)'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF1E3A8A),
            side: const BorderSide(color: Color(0xFF1E3A8A)),
            padding: const EdgeInsets.symmetric(vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPricingButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPlanTile(
                title: 'Mensuel',
                price: AppConfig.monthlyPriceLabel,
                highlighted: false,
                onTap: () => _handleCheckout('monthly'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPlanTile(
                title: 'Annuel',
                price: AppConfig.yearlyPriceLabel,
                badge: AppConfig.yearlySavingsLabel,
                highlighted: true,
                onTap: () => _handleCheckout('yearly'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Paiement sécurisé par Stripe • Sans engagement, annulable en 1 clic',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

  Widget _buildPlanTile({
    required String title,
    required String price,
    String? badge,
    required bool highlighted,
    required VoidCallback onTap,
  }) {
    return Material(
      color: highlighted ? const Color(0xFF1E3A8A) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlighted
                  ? const Color(0xFF1E3A8A)
                  : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              if (badge != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: highlighted ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                price,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: highlighted ? Colors.white : const Color(0xFF1E3A8A),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: highlighted
                      ? Colors.white
                      : const Color(0xFF1E3A8A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'S’abonner',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBenefitRow(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.check_circle_rounded,
              size: 15,
              color: Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }
}
