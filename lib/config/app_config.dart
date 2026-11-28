// app_config.dart — Configuration unifiée Supabase & Stripe pour la suite d'applications éducatives
// (Calculosore, CaméléMots / Lecture par syllabes, et toutes vos futures applications).
//
// Renseignez la MÊME URL Supabase et la MÊME clé publique Anon que dans CaméléMots
// (web/js/config.js) afin qu'un seul compte Google et un seul abonnement Stripe
// débloquent automatiquement toutes vos applications.
//
// Tant que les clés ne sont pas renseignées, l'application fonctionne en mode aperçu local
// sans erreur, avec un bouton « Simuler Gratuit / Pro » pour tout tester.

class AppConfig {
  static const String supabaseUrl = 'https://mpolvlyenxmxazkjrhlu.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_6eNww4iNxFAnjYL2hXmzFg_c4NISJL0';

  // Nom de l'abonnement partagé entre toutes vos applications éducatives
  static const String suiteName = 'Pass Éducatif Pro';

  // URL publique de Calculosore Web (utilisée pour le retour Stripe Checkout / Portail Client)
  static const String appPublicUrl = 'https://calculosore.faunedamental.fr/';

  // Schémas de redirection OAuth2 (Google / Magic Link) par plateforme
  static const String desktopOAuthRedirect = 'calculosore://auth-callback';
  static const String mobileOAuthRedirect = 'com.calculosore.app://auth-callback';

  // Libellés tarifaires affichés (les vrais prix sont configurés dans Stripe)
  static const String monthlyPriceLabel = '2,95 € / mois';
  static const String yearlyPriceLabel = '29,95 € / an';
  static const String yearlySavingsLabel = 'Économisez 15 %';

  // Durée de grâce hors-ligne (en jours) pour les abonnés Pro sans connexion en classe
  static const int offlineGraceDays = 7;

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('VOTRE-PROJET') &&
      !supabaseAnonKey.contains('VOTRE_CLE');
}
