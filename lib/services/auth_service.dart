import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';

class AppUser {
  final String id;
  final String email;
  final String name;
  final String avatarUrl;

  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.avatarUrl = '',
  });

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      final parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }
      return trimmed[0].toUpperCase();
    }
    if (email.isNotEmpty) return email[0].toUpperCase();
    return '?';
  }
}

class SubscriptionInfo {
  final bool isPro;
  final String plan; // 'free' | 'pro_monthly' | 'pro_yearly'
  final String status; // 'active' | 'trialing' | 'past_due' | 'canceled' | 'incomplete' | 'inactive'
  final String provider; // 'stripe' | 'google_play' | 'manual'
  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;
  final bool fromOfflineCache;

  const SubscriptionInfo({
    this.isPro = false,
    this.plan = 'free',
    this.status = 'inactive',
    this.provider = 'stripe',
    this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
    this.fromOfflineCache = false,
  });

  String get planLabel {
    switch (plan) {
      case 'pro_yearly':
        return 'Annuel (${AppConfig.yearlyPriceLabel})';
      case 'pro_monthly':
        return 'Mensuel (${AppConfig.monthlyPriceLabel})';
      default:
        return 'Gratuit';
    }
  }
}

class SavedCalculation {
  final String id;
  final String title;
  final String preview;
  final Map<String, dynamic> gridData;
  final DateTime updatedAt;

  const SavedCalculation({
    required this.id,
    required this.title,
    required this.preview,
    required this.gridData,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'preview': preview,
        'grid_data': gridData,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory SavedCalculation.fromJson(Map<String, dynamic> json) {
    final rawGrid = json['grid_data'];
    return SavedCalculation(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] as String?) ?? 'Calcul sans titre',
      preview: (json['preview'] as String?) ?? '',
      gridData: rawGrid is Map
          ? Map<String, dynamic>.from(rawGrid)
          : <String, dynamic>{},
      updatedAt: DateTime.tryParse((json['updated_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class AuthActionResult {
  final bool ok;
  final String? message;
  final String? error;
  final bool isDemo;

  const AuthActionResult({
    required this.ok,
    this.message,
    this.error,
    this.isDemo = false,
  });
}

class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String _subCacheKey = 'calculosore_sub_cache_v1';
  static const String _demoStateKey = 'calculosore_demo_auth_v1';
  static const String _demoCalcsKey = 'calculosore_demo_saved_calcs_v1';

  SupabaseClient? _client;
  StreamSubscription<AuthState>? _authSub;
  bool _initialized = false;

  bool _isLoading = true;
  bool _isDemoMode = !AppConfig.isConfigured;
  AppUser? _user;
  SubscriptionInfo _subscription = const SubscriptionInfo();

  bool get isLoading => _isLoading;
  bool get isDemoMode => _isDemoMode;
  bool get isConfigured => AppConfig.isConfigured;
  AppUser? get user => _user;
  bool get isSignedIn => _user != null;
  SubscriptionInfo get subscription => _subscription;
  bool get isPro => _subscription.isPro;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    if (!AppConfig.isConfigured) {
      _isDemoMode = true;
      await _loadDemoState();
      _isLoading = false;
      notifyListeners();
      return;
    }

    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      _client = Supabase.instance.client;
      _isDemoMode = false;

      _authSub = _client!.auth.onAuthStateChange.listen((AuthState state) async {
        _user = _mapSupabaseUser(state.session?.user);
        await refreshSubscription();
      });

      _user = _mapSupabaseUser(_client!.auth.currentUser);
      await refreshSubscription();
    } catch (err) {
      debugPrint('Initialisation Supabase impossible, bascule en mode aperçu : $err');
      _isDemoMode = true;
      await _loadDemoState();
    }

    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  AppUser? _mapSupabaseUser(User? sbUser) {
    if (sbUser == null) return null;
    final meta = sbUser.userMetadata ?? <String, dynamic>{};
    final email = sbUser.email ?? '';
    final fallbackName = email.contains('@') ? email.split('@').first : 'Utilisateur';
    final name = (meta['full_name'] as String?) ??
        (meta['name'] as String?) ??
        fallbackName;
    final avatarUrl = (meta['avatar_url'] as String?) ??
        (meta['picture'] as String?) ??
        '';
    return AppUser(
      id: sbUser.id,
      email: email,
      name: name,
      avatarUrl: avatarUrl,
    );
  }

  bool _computeIsPro(Map<String, dynamic>? row) {
    if (row == null) return false;
    final status = row['status'] as String?;
    final activeStatus = status == 'active' || status == 'trialing';
    if (!activeStatus) return false;
    final endStr = row['current_period_end'] as String?;
    if (endStr != null && endStr.isNotEmpty) {
      final endDate = DateTime.tryParse(endStr);
      if (endDate != null) {
        return endDate.isAfter(DateTime.now().toUtc());
      }
    }
    return true;
  }

  String _oauthRedirectUrl() {
    if (kIsWeb) {
      return '${Uri.base.origin}${Uri.base.path}';
    }
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return AppConfig.mobileOAuthRedirect;
    }
    return AppConfig.desktopOAuthRedirect;
  }

  String _stripeReturnUrl() {
    if (kIsWeb) {
      return '${Uri.base.origin}${Uri.base.path}';
    }
    return AppConfig.appPublicUrl;
  }

  Future<SubscriptionInfo> refreshSubscription() async {
    if (_isDemoMode) {
      await _loadDemoState();
      notifyListeners();
      return _subscription;
    }

    if (_client == null || _user == null) {
      _subscription = const SubscriptionInfo();
      notifyListeners();
      return _subscription;
    }

    try {
      final Map<String, dynamic>? data = await _client!
          .from('subscriptions')
          .select('plan, status, provider, current_period_end, cancel_at_period_end')
          .eq('user_id', _user!.id)
          .maybeSingle();

      final isProActive = _computeIsPro(data);
      final endStr = data?['current_period_end'] as String?;

      _subscription = SubscriptionInfo(
        isPro: isProActive,
        plan: (data?['plan'] as String?) ?? 'free',
        status: (data?['status'] as String?) ?? 'inactive',
        provider: (data?['provider'] as String?) ?? 'stripe',
        currentPeriodEnd: endStr != null ? DateTime.tryParse(endStr) : null,
        cancelAtPeriodEnd: data?['cancel_at_period_end'] == true,
        fromOfflineCache: false,
      );

      await _writeSubCache(_user!.id, _subscription);
    } catch (err) {
      // Mode hors-ligne : vérifier le cache avec période de grâce de 7 jours
      final cached = await _readSubCache(_user!.id);
      if (cached != null) {
        _subscription = cached;
      } else {
        debugPrint('Impossible de vérifier l’abonnement en ligne : $err');
      }
    }

    notifyListeners();
    return _subscription;
  }

  Future<AuthActionResult> signInWithGoogle() async {
    if (_isDemoMode) {
      await _setDemoAccount(signedIn: true, isPro: _subscription.isPro);
      return const AuthActionResult(
        ok: true,
        isDemo: true,
        message: 'Connecté en mode aperçu local.',
      );
    }

    if (_client == null) {
      return const AuthActionResult(
        ok: false,
        error: 'Supabase indisponible. Vérifiez votre connexion internet.',
      );
    }

    try {
      await _client!.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: _oauthRedirectUrl(),
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        queryParams: const {'prompt': 'select_account'},
      );
      return const AuthActionResult(ok: true);
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Erreur de connexion Google : $err',
      );
    }
  }

  Future<AuthActionResult> signInWithMagicLink(String email) async {
    final cleaned = email.trim();
    if (cleaned.isEmpty || !cleaned.contains('@')) {
      return const AuthActionResult(
        ok: false,
        error: 'Veuillez entrer une adresse e-mail valide.',
      );
    }

    if (_isDemoMode) {
      await _setDemoAccount(
        signedIn: true,
        email: cleaned,
        isPro: _subscription.isPro,
      );
      return const AuthActionResult(
        ok: true,
        isDemo: true,
        message: 'Connecté en mode aperçu local.',
      );
    }

    if (_client == null) {
      return const AuthActionResult(
        ok: false,
        error: 'Supabase indisponible.',
      );
    }

    try {
      await _client!.auth.signInWithOtp(
        email: cleaned,
        emailRedirectTo: _oauthRedirectUrl(),
      );
      return const AuthActionResult(
        ok: true,
        message: 'Lien de connexion envoyé ! Vérifiez votre boîte e-mail.',
      );
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Impossible d’envoyer le lien : $err',
      );
    }
  }

  Future<void> signOut() async {
    if (_isDemoMode) {
      await _setDemoAccount(signedIn: false, isPro: false);
      return;
    }

    try {
      await _client?.auth.signOut();
    } catch (err) {
      debugPrint('Erreur déconnexion : $err');
    }

    await _clearSubCache();
    _user = null;
    _subscription = const SubscriptionInfo();
    notifyListeners();
  }

  Future<AuthActionResult> startCheckout({String billingPeriod = 'monthly'}) async {
    if (_isDemoMode) {
      await _setDemoAccount(
        signedIn: true,
        isPro: true,
        plan: billingPeriod == 'yearly' ? 'pro_yearly' : 'pro_monthly',
      );
      return const AuthActionResult(
        ok: true,
        isDemo: true,
        message: 'Abonnement Pro activé (mode aperçu local).',
      );
    }

    if (_user == null || _client == null) {
      return const AuthActionResult(
        ok: false,
        error: 'Veuillez d’abord vous connecter avec Google ou par e-mail.',
      );
    }

    try {
      final response = await _client!.functions.invoke(
        'create-checkout-session',
        body: {
          'billingPeriod': billingPeriod,
          'returnUrl': _stripeReturnUrl(),
        },
      );

      final payload = _decodeFunctionPayload(response.data);
      final url = payload?['url'] as String?;
      if (url == null || url.isEmpty) {
        final serverErr = payload?['error'] as String?;
        return AuthActionResult(
          ok: false,
          error: serverErr ?? 'Impossible de lancer le paiement Stripe.',
        );
      }

      final launched = await _openCheckoutUrl(url);
      if (!launched) {
        return const AuthActionResult(
          ok: false,
          error: 'Impossible d’ouvrir la page de paiement Stripe.',
        );
      }
      return const AuthActionResult(ok: true);
    } on FunctionException catch (err) {
      final details = err.details;
      final serverErr = details is Map ? details['error']?.toString() : null;
      return AuthActionResult(
        ok: false,
        error: serverErr ?? 'Impossible de créer la session Stripe (${err.status}).',
      );
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Erreur lors du lancement de Stripe : $err',
      );
    }
  }

  Future<AuthActionResult> openBillingPortal() async {
    if (_isDemoMode) {
      return const AuthActionResult(
        ok: false,
        error: 'En mode aperçu local, utilisez le bouton « Simuler Gratuit / Pro ».',
      );
    }

    if (_user == null || _client == null) {
      return const AuthActionResult(
        ok: false,
        error: 'Veuillez d’abord vous connecter.',
      );
    }

    try {
      final response = await _client!.functions.invoke(
        'create-portal-session',
        body: {'returnUrl': _stripeReturnUrl()},
      );

      final payload = _decodeFunctionPayload(response.data);
      final url = payload?['url'] as String?;
      if (url == null || url.isEmpty) {
        final serverErr = payload?['error'] as String?;
        return AuthActionResult(
          ok: false,
          error: serverErr ?? 'Impossible d’ouvrir le portail de gestion Stripe.',
        );
      }

      final launched = await _openCheckoutUrl(url);
      if (!launched) {
        return const AuthActionResult(
          ok: false,
          error: 'Impossible d’ouvrir le portail client Stripe.',
        );
      }
      return const AuthActionResult(ok: true);
    } on FunctionException catch (err) {
      final details = err.details;
      final serverErr = details is Map ? details['error']?.toString() : null;
      return AuthActionResult(
        ok: false,
        error: serverErr ?? 'Portail client indisponible (${err.status}).',
      );
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Erreur portail Stripe : $err',
      );
    }
  }

  Map<String, dynamic>? _decodeFunctionPayload(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<bool> _openCheckoutUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_self',
    );
  }

  // ==================== Cache hors-ligne (7 jours de grâce) ====================

  Future<SubscriptionInfo?> _readSubCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_subCacheKey);
      if (raw == null) return null;
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      if (parsed['userId'] != userId) return null;

      final cachedAt = (parsed['cachedAt'] as num?)?.toInt() ?? 0;
      const graceMs = AppConfig.offlineGraceDays * 24 * 60 * 60 * 1000;
      if (DateTime.now().millisecondsSinceEpoch - cachedAt > graceMs) {
        return null;
      }

      final endStr = parsed['currentPeriodEnd'] as String?;
      final endDate = endStr != null ? DateTime.tryParse(endStr) : null;
      if (endDate != null && !endDate.isAfter(DateTime.now().toUtc())) {
        return null;
      }

      return SubscriptionInfo(
        isPro: parsed['isPro'] == true,
        plan: (parsed['plan'] as String?) ?? 'free',
        status: (parsed['status'] as String?) ?? 'inactive',
        provider: (parsed['provider'] as String?) ?? 'stripe',
        currentPeriodEnd: endDate,
        cancelAtPeriodEnd: parsed['cancelAtPeriodEnd'] == true,
        fromOfflineCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSubCache(String userId, SubscriptionInfo sub) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _subCacheKey,
        jsonEncode({
          'userId': userId,
          'isPro': sub.isPro,
          'plan': sub.plan,
          'status': sub.status,
          'provider': sub.provider,
          'currentPeriodEnd': sub.currentPeriodEnd?.toIso8601String(),
          'cancelAtPeriodEnd': sub.cancelAtPeriodEnd,
          'cachedAt': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } catch (_) {
      // Ignorer si le stockage local est indisponible
    }
  }

  Future<void> _clearSubCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_subCacheKey);
    } catch (_) {
      // Ignorer
    }
  }

  // ==================== Mode Aperçu Local (avant configuration Supabase) ====================

  Future<void> _loadDemoState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_demoStateKey);
      if (raw == null) {
        _user = null;
        _subscription = const SubscriptionInfo();
        return;
      }
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      final signedIn = parsed['signedIn'] == true;
      final isProDemo = parsed['isPro'] == true;
      _user = signedIn
          ? AppUser(
              id: 'demo-user',
              email: (parsed['email'] as String?) ?? 'enseignant@exemple.fr',
              name: (parsed['name'] as String?) ?? 'Compte Aperçu',
            )
          : null;
      _subscription = SubscriptionInfo(
        isPro: isProDemo,
        plan: isProDemo ? ((parsed['plan'] as String?) ?? 'pro_monthly') : 'free',
        status: isProDemo ? 'active' : 'inactive',
        provider: 'stripe',
        currentPeriodEnd: isProDemo
            ? DateTime.now().toUtc().add(const Duration(days: 30))
            : null,
        cancelAtPeriodEnd: false,
        fromOfflineCache: false,
      );
    } catch (_) {
      _user = null;
      _subscription = const SubscriptionInfo();
    }
  }

  Future<void> _setDemoAccount({
    bool? signedIn,
    String? email,
    bool? isPro,
    String? plan,
  }) async {
    final nextSignedIn = signedIn ?? (_user != null);
    final nextIsPro = nextSignedIn ? (isPro ?? _subscription.isPro) : false;
    final payload = {
      'signedIn': nextSignedIn,
      'email': email ?? _user?.email ?? 'enseignant@exemple.fr',
      'name': 'Compte Aperçu',
      'isPro': nextIsPro,
      'plan': plan ?? (_subscription.plan != 'free' ? _subscription.plan : 'pro_monthly'),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_demoStateKey, jsonEncode(payload));
    } catch (_) {
      // Ignorer
    }
    await _loadDemoState();
    notifyListeners();
  }

  Future<void> toggleDemoPro() async {
    if (!_isDemoMode) return;
    await _setDemoAccount(signedIn: true, isPro: !_subscription.isPro);
  }

  // ==================== Enregistrement des calculs (Pro) ====================

  Future<List<SavedCalculation>> listSavedCalculations() async {
    if (!isPro) return [];

    if (_isDemoMode) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_demoCalcsKey);
        if (raw == null || raw.isEmpty) return [];
        final decoded = jsonDecode(raw);
        if (decoded is! List) return [];
        return decoded
            .whereType<Map>()
            .map((e) => SavedCalculation.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        return [];
      }
    }

    if (_client == null || _user == null) return [];

    try {
      final List<dynamic> data = await _client!
          .from('saved_calculations')
          .select('id, title, preview, grid_data, updated_at')
          .order('updated_at', ascending: false)
          .limit(50);

      return data
          .whereType<Map>()
          .map((e) => SavedCalculation.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (err) {
      debugPrint('Erreur chargement calculs enregistrés : $err');
      return [];
    }
  }

  Future<AuthActionResult> saveCalculation({
    required String title,
    required String preview,
    required Map<String, dynamic> gridData,
  }) async {
    if (!isPro) {
      return const AuthActionResult(
        ok: false,
        error: 'L’enregistrement des calculs est réservé aux abonnés Pro.',
      );
    }

    final cleanTitle = title.trim().isEmpty ? 'Calcul sans titre' : title.trim();

    if (_isDemoMode) {
      try {
        final list = await listSavedCalculations();
        final entry = SavedCalculation(
          id: 'demo-${DateTime.now().millisecondsSinceEpoch}',
          title: cleanTitle,
          preview: preview,
          gridData: gridData,
          updatedAt: DateTime.now(),
        );
        list.insert(0, entry);
        final trimmed = list.take(50).map((e) => e.toJson()).toList();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_demoCalcsKey, jsonEncode(trimmed));
        return const AuthActionResult(
          ok: true,
          isDemo: true,
          message: 'Calcul enregistré (aperçu local).',
        );
      } catch (err) {
        return AuthActionResult(
          ok: false,
          error: 'Impossible d’enregistrer localement : $err',
        );
      }
    }

    if (_client == null || _user == null) {
      return const AuthActionResult(
        ok: false,
        error: 'Veuillez vous connecter pour enregistrer vos calculs.',
      );
    }

    try {
      await _client!.from('saved_calculations').insert({
        'user_id': _user!.id,
        'title': cleanTitle,
        'preview': preview,
        'grid_data': gridData,
      });
      return const AuthActionResult(
        ok: true,
        message: 'Calcul enregistré dans votre compte.',
      );
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Erreur lors de l’enregistrement : $err',
      );
    }
  }

  Future<AuthActionResult> deleteCalculation(String id) async {
    if (!isPro) {
      return const AuthActionResult(ok: false, error: 'Abonnement Pro requis.');
    }

    if (_isDemoMode) {
      try {
        final list = (await listSavedCalculations())
            .where((item) => item.id != id)
            .map((e) => e.toJson())
            .toList();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_demoCalcsKey, jsonEncode(list));
        return const AuthActionResult(ok: true, isDemo: true);
      } catch (err) {
        return AuthActionResult(ok: false, error: '$err');
      }
    }

    if (_client == null || _user == null) {
      return const AuthActionResult(ok: false, error: 'Connexion requise.');
    }

    try {
      await _client!.from('saved_calculations').delete().eq('id', id);
      return const AuthActionResult(ok: true);
    } catch (err) {
      return AuthActionResult(
        ok: false,
        error: 'Impossible de supprimer ce calcul : $err',
      );
    }
  }
}
