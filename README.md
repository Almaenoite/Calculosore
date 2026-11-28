# Calculosore — Opérations posées pour enfants

**Calculosore** fait partie de la suite d'applications éducatives [**Faunedamental**](https://faunedamental.fr/), conçue pour accompagner les enfants, parents, enseignants et AESH dans l'apprentissage des mathématiques fondamentales — sans publicité et sans distraction.

![Aperçu de Calculosore](assets/exemple.png)

## Accès à l'application

- **Portail Faunedamental :** [faunedamental.fr/calculosore](https://faunedamental.fr/calculosore/)
- **Version Web (Cloudflare) :** [calculosore.faunedamental.fr](https://calculosore.faunedamental.fr/)
- **Version Windows (Portable) :** [Télécharger la dernière version](https://github.com/Almaenoite/Calculosore/releases)

## Fonctionnalités pédagogiques

Pensé pour reproduire fidèlement le passage à l'écrit en colonnes sur tableau blanc interactif, ordinateur ou tablette :

- **Pose libre sans clavier :** l'enfant pose ses chiffres sur la grille par simple clic (défilement) ou par appui long (sélecteur complet).
- **Code couleur par rang de position :** unités en bleu, dizaines en rouge, centaines en vert, milliers en jaune, afin de faciliter le repérage visuel (y compris pour les élèves DYS).
- **Additions, soustractions et multiplications :** prise en charge des calculs multi-nombres et des nombres décimaux avec alignement rigoureux des virgules.
- **Retenues & emprunts :** zones dédiées dans chaque case pour noter et barrer les retenues, bourse à retenue latérale (effaçable par double-clic) et chiffres barrables pour la soustraction par emprunt.
- **Barre d'opération intelligente :** s'adapte automatiquement à la largeur exacte du calcul.

## Gratuit et Pass Éducatif Pro

- **Gratuit (sans compte requis) :** simulateur complet d'additions, soustractions et multiplications posées (multi-nombres, décimaux, code couleur, retenues et emprunts).
- **Pass Éducatif Pro (`2,95 € / mois` ou `29,95 € / an`, -15 %) :**
  - **Vérification autonome et stricte** du calcul (alignement des unités, signe opératoire, barre et résultat).
  - **Enregistrement cloud des calculs** pour les recharger en un clic sur Web, Windows et mobile.
  - **Un seul compte Google et un seul abonnement** débloquent les fonctionnalités Pro sur **Calculosore**, **CaméléMots**, **Léoparle** et les futures applications Faunedamental (avec période de grâce hors-ligne de 7 jours en classe).

## Développement & déploiement Web (Cloudflare)

Le projet est développé en **Flutter** (Web + Windows).

- À chaque `push` sur `main`, le workflow GitHub Actions (`.github/workflows/deploy.yml`) compile automatiquement la version Web (`flutter build web --release --base-href "/"`) et la publie sur la branche **`cloudflare-web`** avec son fichier `wrangler.jsonc`.
- Cloudflare Workers déploie automatiquement cette branche sur `calculosore.faunedamental.fr`.

## Contact

Pour toute question, suggestion pédagogique ou signalement : **faunedamental@gmail.com** — [faunedamental.fr](https://faunedamental.fr/)
