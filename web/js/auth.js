// auth.js — Authentification Google/Magic Link, Pass Éducatif Pro (Stripe)
// et sauvegarde cloud des calculs (table saved_calculations) pour Calculosore
(function (global) {
  'use strict';

  const SUB_CACHE_KEY = 'calculosore_sub_cache_v1';
  const DEMO_STATE_KEY = 'calculosore_demo_auth_v1';
  const DEMO_CALCS_KEY = 'calculosore_demo_saved_calcs_v1';

  const listeners = new Set();
  let supabaseClient = null;
  let initialized = false;

  const state = {
    isLoading: true,
    isDemoMode: true,
    user: null,
    subscription: {
      isPro: false,
      plan: 'free',
      status: 'inactive',
      provider: 'stripe',
      currentPeriodEnd: null,
      cancelAtPeriodEnd: false,
      fromOfflineCache: false
    }
  };

  function getConfig() {
    return global.CalculosoreConfig || {};
  }

  function isElectron() {
    return Boolean(global.calculosoreDesktop);
  }

  function isCapacitor() {
    return Boolean(global.Capacitor && typeof global.Capacitor.isNativePlatform === 'function' && global.Capacitor.isNativePlatform());
  }

  function notify() {
    listeners.forEach((fn) => {
      try {
        fn(getState());
      } catch (e) {
        console.error(e);
      }
    });
  }

  function getState() {
    return {
      isLoading: state.isLoading,
      isDemoMode: state.isDemoMode,
      user: state.user,
      isSignedIn: Boolean(state.user),
      isPro: Boolean(state.subscription.isPro),
      subscription: { ...state.subscription }
    };
  }

  function mapUser(sbUser) {
    if (!sbUser) return null;
    const meta = sbUser.user_metadata || {};
    const email = sbUser.email || '';
    const fallback = email.includes('@') ? email.split('@')[0] : 'Utilisateur';
    const name = meta.full_name || meta.name || fallback;
    const parts = name.trim().split(/\s+/);
    const initials =
      parts.length >= 2 && parts[0] && parts[1]
        ? (parts[0][0] + parts[1][0]).toUpperCase()
        : (name[0] || email[0] || '?').toUpperCase();

    return {
      id: sbUser.id,
      email,
      name,
      initials,
      avatarUrl: meta.avatar_url || meta.picture || ''
    };
  }

  function computeIsPro(row) {
    if (!row) return false;
    if (row.status !== 'active' && row.status !== 'trialing') return false;
    if (row.current_period_end) {
      const end = new Date(row.current_period_end);
      if (!Number.isNaN(end.getTime())) {
        return end.getTime() > Date.now();
      }
    }
    return true;
  }

  function getOAuthRedirectUrl() {
    const cfg = getConfig();
    if (isElectron()) return cfg.OAUTH_REDIRECTS?.desktop || 'calculosore://auth-callback';
    if (isCapacitor()) return cfg.OAUTH_REDIRECTS?.android || 'fr.faunedamental.calculosore://auth-callback';
    if (global.location.protocol === 'http:' || global.location.protocol === 'https:') {
      return global.location.origin + global.location.pathname;
    }
    return cfg.APP_PUBLIC_URL || 'https://calculosore.faunedamental.fr/';
  }

  function getStripeReturnUrl() {
    const cfg = getConfig();
    if (
      !isElectron() &&
      !isCapacitor() &&
      (global.location.protocol === 'http:' || global.location.protocol === 'https:')
    ) {
      return global.location.origin + global.location.pathname;
    }
    return cfg.APP_PUBLIC_URL || 'https://calculosore.faunedamental.fr/';
  }

  async function openExternalUrl(url) {
    if (isElectron() && global.calculosoreDesktop.openExternal) {
      await global.calculosoreDesktop.openExternal(url);
      return;
    }
    if (isCapacitor() && global.Capacitor?.Plugins?.Browser?.open) {
      await global.Capacitor.Plugins.Browser.open({ url });
      return;
    }
    global.location.href = url;
  }

  function readSubCache(userId) {
    try {
      const raw = localStorage.getItem(SUB_CACHE_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      if (parsed.userId !== userId) return null;
      const graceMs = (getConfig().OFFLINE_GRACE_DAYS || 7) * 24 * 60 * 60 * 1000;
      if (Date.now() - (parsed.cachedAt || 0) > graceMs) return null;
      if (parsed.currentPeriodEnd && new Date(parsed.currentPeriodEnd).getTime() <= Date.now()) {
        return null;
      }
      return {
        isPro: Boolean(parsed.isPro),
        plan: parsed.plan || 'free',
        status: parsed.status || 'inactive',
        provider: parsed.provider || 'stripe',
        currentPeriodEnd: parsed.currentPeriodEnd || null,
        cancelAtPeriodEnd: Boolean(parsed.cancelAtPeriodEnd),
        fromOfflineCache: true
      };
    } catch {
      return null;
    }
  }

  function writeSubCache(userId, sub) {
    try {
      localStorage.setItem(
        SUB_CACHE_KEY,
        JSON.stringify({
          userId,
          ...sub,
          cachedAt: Date.now()
        })
      );
    } catch {
      // ignore
    }
  }

  function loadDemoState() {
    try {
      const raw = localStorage.getItem(DEMO_STATE_KEY);
      if (!raw) {
        state.user = null;
        state.subscription = { isPro: false, plan: 'free', status: 'inactive', provider: 'stripe', currentPeriodEnd: null, cancelAtPeriodEnd: false, fromOfflineCache: false };
        return;
      }
      const p = JSON.parse(raw);
      state.user = p.signedIn
        ? { id: 'demo-user', email: p.email || 'enseignant@exemple.fr', name: 'Compte Aperçu', initials: 'CA', avatarUrl: '' }
        : null;
      state.subscription = {
        isPro: Boolean(p.signedIn && p.isPro),
        plan: p.isPro ? (p.plan || 'pro_monthly') : 'free',
        status: p.isPro ? 'active' : 'inactive',
        provider: 'stripe',
        currentPeriodEnd: p.isPro ? new Date(Date.now() + 30 * 86400000).toISOString() : null,
        cancelAtPeriodEnd: false,
        fromOfflineCache: false
      };
    } catch {
      state.user = null;
    }
  }

  function saveDemoState(patch) {
    const nextSignedIn = patch.signedIn !== undefined ? patch.signedIn : Boolean(state.user);
    const nextPro = nextSignedIn ? (patch.isPro !== undefined ? patch.isPro : state.subscription.isPro) : false;
    try {
      localStorage.setItem(
        DEMO_STATE_KEY,
        JSON.stringify({
          signedIn: nextSignedIn,
          email: patch.email || state.user?.email || 'enseignant@exemple.fr',
          isPro: nextPro,
          plan: patch.plan || (state.subscription.plan !== 'free' ? state.subscription.plan : 'pro_monthly')
        })
      );
    } catch {
      // ignore
    }
    loadDemoState();
    notify();
  }

  async function handleDeepLinkCallback(callbackUrl) {
    if (!supabaseClient || !callbackUrl) return;
    try {
      const parsed = new URL(callbackUrl);
      const code = parsed.searchParams.get('code');
      if (code) {
        await supabaseClient.auth.exchangeCodeForSession(code);
        await refreshSubscription();
      }
    } catch (err) {
      console.error('Callback OAuth:', err);
    }
  }

  async function init() {
    if (initialized) return getState();
    initialized = true;

    const cfg = getConfig();
    if (!cfg.isConfigured || !cfg.isConfigured() || !global.supabase || !global.supabase.createClient) {
      state.isDemoMode = true;
      loadDemoState();
      state.isLoading = false;
      notify();
      return getState();
    }

    try {
      supabaseClient = global.supabase.createClient(cfg.SUPABASE_URL, cfg.SUPABASE_ANON_KEY, {
        auth: {
          flowType: 'pkce',
          detectSessionInUrl: true,
          persistSession: true,
          autoRefreshToken: true
        }
      });
      state.isDemoMode = false;

      if (isElectron() && global.calculosoreDesktop.onAuthCallback) {
        global.calculosoreDesktop.onAuthCallback(handleDeepLinkCallback);
      }
      if (isCapacitor() && global.Capacitor?.Plugins?.App?.addListener) {
        global.Capacitor.Plugins.App.addListener('appUrlOpen', (ev) => {
          if (ev && ev.url) handleDeepLinkCallback(ev.url);
        });
      }

      supabaseClient.auth.onAuthStateChange(async (_event, session) => {
        state.user = mapUser(session?.user || null);
        await refreshSubscription();
      });

      const { data } = await supabaseClient.auth.getSession();
      state.user = mapUser(data?.session?.user || null);
      await refreshSubscription();
    } catch (err) {
      console.warn('Bascule aperçu local:', err);
      state.isDemoMode = true;
      loadDemoState();
    }

    state.isLoading = false;
    notify();
    return getState();
  }

  async function refreshSubscription() {
    if (state.isDemoMode) {
      loadDemoState();
      notify();
      return state.subscription;
    }

    if (!supabaseClient || !state.user) {
      state.subscription = { isPro: false, plan: 'free', status: 'inactive', provider: 'stripe', currentPeriodEnd: null, cancelAtPeriodEnd: false, fromOfflineCache: false };
      notify();
      return state.subscription;
    }

    try {
      const { data, error } = await supabaseClient
        .from('subscriptions')
        .select('plan, status, provider, current_period_end, cancel_at_period_end')
        .eq('user_id', state.user.id)
        .maybeSingle();

      if (error) throw error;

      state.subscription = {
        isPro: computeIsPro(data),
        plan: data?.plan || 'free',
        status: data?.status || 'inactive',
        provider: data?.provider || 'stripe',
        currentPeriodEnd: data?.current_period_end || null,
        cancelAtPeriodEnd: Boolean(data?.cancel_at_period_end),
        fromOfflineCache: false
      };
      writeSubCache(state.user.id, state.subscription);
    } catch {
      const cached = readSubCache(state.user.id);
      if (cached) state.subscription = cached;
    }

    notify();
    return state.subscription;
  }

  async function signInWithGoogle() {
    if (state.isDemoMode) {
      saveDemoState({ signedIn: true });
      return { ok: true, message: 'Connecté en mode aperçu local.' };
    }
    try {
      const skipBrowserRedirect = isElectron() || isCapacitor();
      const { data, error } = await supabaseClient.auth.signInWithOAuth({
        provider: 'google',
        options: {
          redirectTo: getOAuthRedirectUrl(),
          skipBrowserRedirect,
          queryParams: { prompt: 'select_account' }
        }
      });
      if (error) throw error;
      if (skipBrowserRedirect && data?.url) {
        await openExternalUrl(data.url);
      }
      return { ok: true };
    } catch (err) {
      return { ok: false, error: `Erreur de connexion Google : ${err.message || err}` };
    }
  }

  async function signInWithMagicLink(email) {
    const clean = (email || '').trim();
    if (!clean || !clean.includes('@')) {
      return { ok: false, error: 'Veuillez entrer une adresse e-mail valide.' };
    }
    if (state.isDemoMode) {
      saveDemoState({ signedIn: true, email: clean });
      return { ok: true, message: 'Connecté en mode aperçu local.' };
    }
    try {
      const { error } = await supabaseClient.auth.signInWithOtp({
        email: clean,
        options: { emailRedirectTo: getOAuthRedirectUrl() }
      });
      if (error) throw error;
      return { ok: true, message: 'Lien de connexion envoyé ! Vérifiez votre boîte e-mail.' };
    } catch (err) {
      return { ok: false, error: `Impossible d'envoyer le lien : ${err.message || err}` };
    }
  }

  async function signOut() {
    if (state.isDemoMode) {
      saveDemoState({ signedIn: false, isPro: false });
      return;
    }
    try {
      await supabaseClient?.auth.signOut();
    } catch {
      // ignore
    }
    try {
      localStorage.removeItem(SUB_CACHE_KEY);
    } catch {
      // ignore
    }
    state.user = null;
    state.subscription = { isPro: false, plan: 'free', status: 'inactive', provider: 'stripe', currentPeriodEnd: null, cancelAtPeriodEnd: false, fromOfflineCache: false };
    notify();
  }

  async function startCheckout(billingPeriod = 'monthly') {
    if (state.isDemoMode) {
      saveDemoState({ signedIn: true, isPro: true, plan: billingPeriod === 'yearly' ? 'pro_yearly' : 'pro_monthly' });
      return { ok: true, message: 'Pass Éducatif Pro activé (mode aperçu local).' };
    }
    if (!state.user || !supabaseClient) {
      return { ok: false, error: "Veuillez d'abord vous connecter avec Google ou par e-mail." };
    }
    try {
      const { data, error } = await supabaseClient.functions.invoke('create-checkout-session', {
        body: { billingPeriod, returnUrl: getStripeReturnUrl() }
      });
      if (error) throw error;
      const payload = typeof data === 'string' ? JSON.parse(data) : data;
      if (!payload?.url) return { ok: false, error: payload?.error || 'Impossible de lancer Stripe.' };
      await openExternalUrl(payload.url);
      return { ok: true };
    } catch (err) {
      return { ok: false, error: `Erreur Stripe : ${err.message || err}` };
    }
  }

  async function openBillingPortal() {
    if (state.isDemoMode) {
      return { ok: false, error: 'En mode aperçu local, utilisez le bouton « Simuler Gratuit / Pro ».' };
    }
    if (!state.user || !supabaseClient) {
      return { ok: false, error: "Veuillez d'abord vous connecter." };
    }
    try {
      const { data, error } = await supabaseClient.functions.invoke('create-portal-session', {
        body: { returnUrl: getStripeReturnUrl() }
      });
      if (error) throw error;
      const payload = typeof data === 'string' ? JSON.parse(data) : data;
      if (!payload?.url) return { ok: false, error: payload?.error || 'Portail client indisponible.' };
      await openExternalUrl(payload.url);
      return { ok: true };
    } catch (err) {
      return { ok: false, error: `Erreur portail Stripe : ${err.message || err}` };
    }
  }

  // ==================== Calculs enregistrés (Pro) ====================

  async function listSavedCalculations() {
    if (!state.subscription.isPro) return [];
    if (state.isDemoMode) {
      try {
        return JSON.parse(localStorage.getItem(DEMO_CALCS_KEY) || '[]');
      } catch {
        return [];
      }
    }
    if (!supabaseClient || !state.user) return [];
    try {
      const { data, error } = await supabaseClient
        .from('saved_calculations')
        .select('id, title, preview, grid_data, updated_at')
        .order('updated_at', { ascending: false })
        .limit(50);
      if (error) throw error;
      return data || [];
    } catch {
      return [];
    }
  }

  async function saveCalculation({ title, preview, gridData }) {
    if (!state.subscription.isPro) {
      return { ok: false, error: "L'enregistrement des calculs est réservé aux abonnés Pro." };
    }
    const cleanTitle = (title || '').trim() || 'Calcul sans titre';
    if (state.isDemoMode) {
      const list = await listSavedCalculations();
      list.unshift({
        id: `demo-${Date.now()}`,
        title: cleanTitle,
        preview: preview || '',
        grid_data: gridData,
        updated_at: new Date().toISOString()
      });
      localStorage.setItem(DEMO_CALCS_KEY, JSON.stringify(list.slice(0, 50)));
      return { ok: true, message: 'Calcul enregistré (aperçu local).' };
    }
    if (!supabaseClient || !state.user) {
      return { ok: false, error: 'Veuillez vous connecter pour enregistrer vos calculs.' };
    }
    try {
      const { error } = await supabaseClient.from('saved_calculations').insert({
        user_id: state.user.id,
        title: cleanTitle,
        preview: preview || '',
        grid_data: gridData
      });
      if (error) throw error;
      return { ok: true, message: 'Calcul enregistré dans votre compte.' };
    } catch (err) {
      return { ok: false, error: `Erreur lors de l'enregistrement : ${err.message || err}` };
    }
  }

  async function deleteCalculation(id) {
    if (!state.subscription.isPro) return { ok: false, error: 'Abonnement Pro requis.' };
    if (state.isDemoMode) {
      const list = (await listSavedCalculations()).filter((x) => x.id !== id);
      localStorage.setItem(DEMO_CALCS_KEY, JSON.stringify(list));
      return { ok: true };
    }
    if (!supabaseClient || !state.user) return { ok: false, error: 'Connexion requise.' };
    try {
      const { error } = await supabaseClient.from('saved_calculations').delete().eq('id', id);
      if (error) throw error;
      return { ok: true };
    } catch (err) {
      return { ok: false, error: err.message || String(err) };
    }
  }

  global.CalculosoreAuth = {
    init,
    getState,
    subscribe(fn) {
      listeners.add(fn);
      return () => listeners.delete(fn);
    },
    refreshSubscription,
    signInWithGoogle,
    signInWithMagicLink,
    signOut,
    startCheckout,
    openBillingPortal,
    toggleDemoPro() {
      if (state.isDemoMode) saveDemoState({ signedIn: true, isPro: !state.subscription.isPro });
    },
    listSavedCalculations,
    saveCalculation,
    deleteCalculation
  };
})(window);
