// config.js — Configuration unifiée Supabase & Stripe pour Calculosore
// Partage le MÊME projet Supabase et le MÊME « Pass Éducatif Pro »
// que CaméléMots et Léoparle (suite Faunedamental).
(function (global) {
  'use strict';

  const CONFIG = {
    SUPABASE_URL: 'https://mpolvlyenxmxazkjrhlu.supabase.co',
    SUPABASE_ANON_KEY: 'sb_publishable_6eNww4iNxFAnjYL2hXmzFg_c4NISJL0',

    SUITE_NAME: 'Pass Éducatif Pro',
    APP_PUBLIC_URL: 'https://calculosore.faunedamental.fr/',

    OAUTH_REDIRECTS: {
      desktop: 'calculosore://auth-callback',
      android: 'fr.faunedamental.calculosore://auth-callback'
    },

    PRICING: {
      monthlyLabel: '2,95 € / mois',
      yearlyLabel: '29,95 € / an',
      yearlySavings: 'Économisez 15 %'
    },

    OFFLINE_GRACE_DAYS: 7,

    isConfigured() {
      return (
        Boolean(this.SUPABASE_URL) &&
        Boolean(this.SUPABASE_ANON_KEY) &&
        !this.SUPABASE_URL.includes('VOTRE-PROJET') &&
        !this.SUPABASE_ANON_KEY.includes('VOTRE_CLE')
      );
    }
  };

  global.CalculosoreConfig = CONFIG;
})(window);
