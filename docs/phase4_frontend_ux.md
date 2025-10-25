# Syntra Phase 4 – Frontend & UX Implementation Plan

Document de travail couvrant la conception et la livraison de l'application web Syntra pour HyperEVM, en
alignement avec le MVP "points-only" et la feuille de route ve(3,3).

## 1. Objectifs & périmètre
- Proposer une UX fluide pour les modules Swap, Liquidity et Dashboard Points en dark mode par défaut.
- Assurer la compatibilité WalletConnect + wallets HyperEVM et l'internationalisation (EN) extensible.
- Connecter le frontend à l'indexer Node.js et aux contrats avec configuration runtime via `.env`/`config.json`.
- Garantir performance, accessibilité et sécurité côté client avant le lancement public.

## 2. Stack & conventions
- **Framework** : React 18 + Next.js 14 (App Router) ou alternative Vite + React si SEO SSR non requis.
- **Langage** : TypeScript strict, ESLint + Prettier + Stylelint.
- **State management** : Zustand/Redux Toolkit pour états globaux (wallet, pools, points), React Query pour data fetching.
- **UI** : TailwindCSS + design system maison (tokens de couleurs, spacing) avec support dark mode par défaut.
- **Wallet** : `@walletconnect/ethereum-provider` + connecteurs custom HyperEVM, abstraction via wagmi/viem.
- **i18n** : `next-intl` ou `react-i18next` pour rendre la localisation extensible, EN par défaut.
- **Tests** : Vitest/Jest pour unitaires, Playwright/Cypress pour e2e, Storybook pour documentation UI.

## 3. Architecture applicative
### 3.1 Structure des pages/modules
- `/swap` : sélection tokenA/tokenB, saisie montant, affichage prix, slippage, frais, impact prix, confirm modal.
- `/pool` : liste pools (volatiles/stables), TVL, APR estimée, filtres. Detail pool avec graphiques, add/remove liquidity.
- `/points` : dashboard leaderboard, points accumulés par utilisateur, règles de distribution, historique boosts.
- `/analytics` (optionnel V1) : graph volume/TVL, export CSV.
- `/admin` (protégé) : visualisation paramètres multisig, statut indexer, rerun jobs (optionnel).
- Header/footer minimal, bannière annonces (maintenance, boosts spéciaux).

### 3.2 Services & intégrations
- **API layer** : hooks `usePools`, `useLeaderboard`, `useUserPoints`, `useSwapQuote` consommant l'indexer REST/GraphQL.
- **On-chain interactions** : viem/ethers v6, appels router avec estimation gas, support slippage configurable.
- **Configuration runtime** : fichier `public/config.json` généré à build ou fetché au boot contenant RPC, addresses, chainId, URLs API.
- **Points system** : affichage boosts selon jour courant, countdown vers changements de phase.
- **Notifications** : toasts (sonneries) pour succès/erreur swap/LP, modals d'avertissement (slippage élevé, pool déséquilibré).

### 3.3 Performance & UX
- Code splitting par page, utilisation Suspense/React.lazy.
- Caching agressif via React Query + revalidation background.
- Skeleton states pour loaders, transitions fluides (Framer Motion optionnel).
- Mobile-first responsive (>=360px), gestures simplifiées pour swap.
- Accessibilité : ARIA labels, contraste WCAG AA, navigation clavier complète.

### 3.4 Sécurité & conformité
- Validation entrées (montants, slippage) côté client + sanitization.
- Blocklist OFAC : fetch liste depuis service backend, appliquer sur connexion wallet.
- Protection phishing : avertissement si RPC non HyperEVM, signature message de consentement optionnel.
- Jamais stocker clés privées, ne conserver que `address` et `connectorId` en mémoire volatile.

## 4. Plan de développement
| Sprint | Durée | Objectifs clés | Livrables |
| --- | --- | --- | --- |
| F1 | 1 semaine | Setup repo frontend, theming dark mode, intégration WalletConnect | Base Next.js/Vite, config lint/test, Provider wallet |
| F2 | 1 semaine | Implémenter module Swap (UI + intégration router/testnet) | Page `/swap`, tests unitaires hooks, mock API |
| F3 | 1 semaine | Développer module Pools (listing + détail + add/remove) | Pages `/pool`, composants graphiques, stories Storybook |
| F4 | 0,5 semaine | Dashboard Points + leaderboard, intégration indexer | Page `/points`, fetch hooks, graphiques boosts |
| F5 | 0,5 semaine | Tests e2e, hardening sécurité, monitoring frontend (Sentry) | Suite Playwright, bundle analyse, doc déploiement |

## 5. Tests & validation
- **Unitaires** : Vitest/Jest sur hooks (calcul slippage, format points, stats APR).
- **Composants** : Storybook + tests visuels Chromatic (ou Percy).
- **E2E** : Playwright avec wallet mock (signer simulé) pour scénarios swap, LP, leaderboard.
- **Performance** : Lighthouse >= 85 (mobile) sur pages critiques, bundle analyzer < 300 kB JS initial.
- **Accessibilité** : axe DevTools, tests manuels clavier/screen reader.

## 6. Livrables clés
- `apps/web/` : code Next.js/Vite structuré, documentation README.
- `design-system/` : tokens Tailwind, composants partagés, guidelines Figma.
- `public/config.example.json` + `env.example` : paramètres runtime.
- Tests (unitaires/e2e) + Storybook déployable (Chromatic/Vercel preview).
- Guides utilisateur (FAQ swap/LP, onboarding wallet) en Markdown.

## 7. Risques & mitigations
- **Latence API** : mettre en place fallback caches et retries exponentiels.
- **Incohérences points** : afficher timestamp dernière synchro, bouton refresh, logs Sentry.
- **Volumes élevés** : optimiser rendering (memo, virtualization), limiter rerenders.
- **Défaillance wallet provider** : support de fallback RPC/connector, message d'état clair.

## 8. Critères d'acceptation
- Frontend fonctionnel sur testnet HyperEVM avec swaps/LP/points opérationnels.
- Paramétrage entièrement configurable via `.env` + `config.json` (aucune adresse hardcodée en code source).
- Suite de tests (unitaires + e2e) verte, audit UX/accessibilité validé.
- Observabilité client (Sentry/LogRocket) en place, runbook incidents front documenté.


## Mise à jour (2025-10-25)
- Frontend Vite + React livré dans `packages/frontend` avec dashboard swap/pools/points.
- Tests UI (Testing Library + Vitest) couvrent les composants clés.
- Style dark mode via Tailwind et configuration runtime `VITE_INDEXER_URL`.
