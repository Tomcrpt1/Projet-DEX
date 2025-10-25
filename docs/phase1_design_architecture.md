# Syntra Phase 1 – Design & Architecture

Document de référence pour cadrer la conception fonctionnelle et technique du MVP Syntra avant le développement des contrats (Phase 2).

## 1. Vision produit & objectifs
- **Objectif principal :** livrer un AMM performant sur HyperEVM, combinant pools volatiles et stables, et un système de points incitatif pré-token.
- **KPIs Phase points-only :** TVL ≥ 5 M$, volume quotidien ≥ 500 k$, rétention via leaderboard points.
- **Principes directeurs :** simplicité UX (référence Uniswap), transparence points, architecture modulaire pour accueillir ve(3,3) et le token ultérieurement.

## 2. Personas & user stories essentielles
| Persona | Objectifs principaux | User stories critiques |
| --- | --- | --- |
| Trader | Swap rapide, visibilité sur coûts | Connecter wallet, simuler prix/frais, exécuter swap, suivre points quotidiens |
| LP | Générer rendements, suivre positions | Déposer/retirer sur pool stable/volatile, visualiser parts, frais, points |
| Referral | Amener trafic qualifié | Générer lien unique, suivre points propres/filleuls |
| Admin multisig | Gouverner paramètres & sécurité | Whitelist tokens, créer pools, ajuster frais/boosts, surveiller metrics |

## 3. Spécification fonctionnelle détaillée
### 3.1 Swap
- Support des paires : HUSD/USDC, WETH/HUSD, HYPER/WETH dès la V1.
- Gestion du slippage paramétrable par l’utilisateur, estimation prix via TWAP interne.
- Détails de transaction : montant reçu estimé, frais (0,25 % LP / 0,05 % trésor), impact prix, délais confirmation.

### 3.2 Liquidité
- Création de positions sur pools volatiles (x·y=k) et stables (courbe type Curve) avec guides de proportion.
- Distribution automatique des frais aux LP proportionnellement à la part du pool.
- Events `Mint`/`Burn`/`Collect` pour suivi off-chain des positions et points.

### 3.3 Système de points
- Émission quotidienne fixe : 10 000 000 points (70 % LP, 25 % traders, 5 % referrals).
- Boosts temporels : J1-14 ×2, J15-45 ×1.5, puis ×1 avec décroissance 3 %/semaine à partir de J46.
- Indexer off-chain calcule les points en agrégeant les events, applique boosts et décote temporelle, et publie leaderboard.

### 3.4 Referral
- Génération off-chain d’ID referral uniques (hash salé).
- Attribution des points referral basée sur volume de swap des filleuls.
- Visualisation du réseau referral et des points cumulés via dashboard.

### 3.5 Administration
- Multisig 3/5 propriétaire des modules critiques : factory, config registry, fee vault.
- Possibilité de geler un pool, de mettre à jour les paramètres de frais, de gérer la blocklist, sans redeployer.
- CLI et panneau interne pour auditer l’état des pools, volumes, points.

### 3.6 Monitoring & reporting
- Dashboard unifié volume/TVL/points/leaderboard alimenté par l’indexer.
- Exports CSV hebdomadaires pour audits et bug bounty.

## 4. Architecture technique cible
### 4.1 Composants on-chain
- `SyntraFactory` : enregistre tokens whitelists, déploie pools, maintient mapping paires → pool.
- `SyntraPool` (volatile) : logique x·y=k, suivi des réserves, émission events `Swap`, `Mint`, `Burn`.
- `SyntraStablePool` : invariant stable inspiré de Curve, support multiple tokens (min 2), amplification configurable.
- `SyntraRouter` : interface unique pour swaps, ajouts/retraits de liquidité, validations slippage.
- `SyntraFeeVault` : coffre trésorerie (0,05 %), retraits par multisig uniquement.
- `SyntraConfigRegistry` : stocke paramètres dynamiques (frais, boosts, blocklist, TWAP window) modifiables via multisig.

### 4.2 Composants off-chain
- **Indexer Node.js** : service TypeScript utilisant ethers.js + PostgreSQL. Consume events via WebSocket, maintient états agrégés, calcule points, expose API REST/GraphQL.
- **Base de données** : PostgreSQL avec schéma détaillé (cf. section 6).
- **Cache** : Redis optionnel pour leaderboard temps réel (<100 ms).
- **Frontend SPA** : app React + Vite, modules Swap, Pools, Dashboard Points/Referrals, Admin (protégé).
- **Admin tooling** : scripts Node.js/Foundry pour déploiement, configuration, snapshots d’état.

### 4.3 Flux principaux
1. **Swap** : utilisateur via frontend → `SyntraRouter` → exécution dans pool → events `Swap` → indexer met à jour TVL, volume, points.
2. **LP add/remove** : call `addLiquidity`/`removeLiquidity` → events `Mint`/`Burn` → indexer ajuste parts, points, leaderboard LP.
3. **Collect fees** : `collectFees` via router → events `FeesCollected` → indexer ventile entre LP et trésor.
4. **Config update** : multisig → `SyntraConfigRegistry` → event `ConfigUpdated` → indexer recharge paramètres et invalide caches.
5. **Blocklist** : multisig → `updateBlocklist` → pools vérifient blocklist sur entrée swap/liquidity.

### 4.4 Diagramme logique (texte)
```
[Frontend SPA] --(WalletConnect)-- [Wallet HyperEVM]
     |                               |
     |  RPC/ABIs                     | tx
     v                               v
[HyperEVM Contracts] <---- events ---- [Indexer Node.js] ----> [PostgreSQL]
     ^                                                           |
     | REST/GraphQL API                                           v
     '-------------------------- [Dashboard & Leaderboard] <------'
```

## 5. Spécification des modules
| Module | Responsabilités | Interfaces clés |
| --- | --- | --- |
| `SyntraFactory` | Créer pools, maintenir registry, restreindre tokens | `createPool`, `setWhitelist`, events `PoolCreated` |
| `SyntraRouter` | Proxy unique swap/liquidity, validations slippage | `swapExactTokens`, `addLiquidity`, `removeLiquidity` |
| `SyntraPool` | Gestion réserves, calcul prix spot, émission events | `getReserves`, `swap`, `mint`, `burn` |
| `SyntraStablePool` | Invariant stable, amplification paramétrable | `getDy`, `swap`, `mint`, `burn`, `setAmplification` |
| `SyntraFeeVault` | Stockage fees trésorerie, retraits multisig | `depositFees`, `withdraw(address,uint256)` |
| `SyntraConfigRegistry` | Paramètres dynamiques (frais, boosts, blocklist) | `updateFees`, `updateBoosts`, `updateBlocklist` |
| `PointsIndexer` | Agréger events, calculer points & leaderboard | WebSocket Ethereum, Jobs CRON, API REST/GraphQL |
| `Frontend SPA` | UX swap/liquidité/points/referral | Pages Swap, Pools, Dashboard, Admin |
| `Admin CLI` | Déploiement, snapshots, mises à jour config | Scripts TypeScript Foundry/Hardhat |

## 6. Modèle de données & schémas
### 6.1 Base PostgreSQL
| Table | Champs principaux | Source |
| --- | --- | --- |
| `wallets` | `address (PK)`, `created_at`, `last_seen` | events on-chain |
| `pools` | `id`, `type`, `token0`, `token1`, `amp`, `created_at` | events `PoolCreated` |
| `pool_stats_daily` | `pool_id`, `date`, `tvl_usd`, `volume_usd`, `fees_usd` | indexer calculs |
| `liquidity_positions` | `id`, `wallet`, `pool_id`, `liquidity`, `share`, `last_update` | events `Mint`/`Burn` |
| `swaps` | `tx_hash`, `wallet`, `pool_id`, `amount_in`, `amount_out`, `timestamp` | events `Swap` |
| `points_daily` | `wallet`, `date`, `lp_points`, `swap_points`, `referral_points`, `multiplier_applied` | job points |
| `referrals` | `referral_id`, `referrer_wallet`, `created_at`, `salted_hash` | génération off-chain |
| `referral_links` | `referral_id`, `referee_wallet`, `first_swap_at` | indexer |
| `config_history` | `param`, `value`, `effective_from`, `tx_hash` | events `ConfigUpdated` |

### 6.2 Stockage complémentaire
- **Redis (optionnel)** : clés `leaderboard:daily`, `leaderboard:weekly`, TTL 5 min.
- **Object storage** : exports CSV hebdomadaires `points_snapshot_YYYYMMDD.csv`.

## 7. Intégrations & configuration (.env)
### Variables globales
- `HYPER_EVM_RPC_URL`, `HYPER_EVM_CHAIN_ID`, `DEPLOYER_PRIVATE_KEY`, `MULTISIG_ADDRESS`.

### Contrats & protocole
- `DEFAULT_SWAP_FEE_BPS`, `LP_FEE_SHARE_BPS`, `TREASURY_FEE_SHARE_BPS`.
- `TWAP_WINDOW_SECONDS` (>= 1800), `MAX_SLIPPAGE_BPS` (par défaut 100 = 1 %).
- `POINTS_DAILY_EMISSION`, `POINTS_BOOST_PHASES` (JSON), `POINTS_DECAY_RATE`.
- `REFERRAL_FEE_SHARE_BPS` (pour future version token si applicable).

### Indexer & backend
- `INDEXER_WS_RPC_URL`, `POSTGRES_URI`, `REDIS_URI`, `API_PORT`, `REFERRAL_SALT`, `LEADERBOARD_REFRESH_CRON`.
- `PRICE_FEED_SOURCE=TWAP_INTERNAL` (flag pour basculer vers oracles externes plus tard).

### Frontend
- `VITE_RPC_URL`, `VITE_CHAIN_ID`, `VITE_FACTORY_ADDRESS`, `VITE_ROUTER_ADDRESS`, `VITE_INDEXER_API`, `VITE_ANALYTICS_KEY`.

## 8. Contraintes non fonctionnelles
- **Performance** : latence swap < 3 s (incl. signature), actualisation leaderboard < 60 s.
- **Disponibilité** : indexer et API ≥ 99 %, jobs points relancés automatiquement via queue.
- **Scalabilité** : support 50 k utilisateurs uniques/mois, 10 k swaps/jour.
- **Compliance** : respect blocklist OFAC, pas de KYC, logs conservés 90 jours.

## 9. Sécurité & gouvernance
- Multisig 3/5 (hardware wallets) contrôlant factory, registry, fee vault.
- Tests unitaires + fuzzing (Foundry) sur pools/routers ; couverture > 90 % logique critique.
- Static analysis (Slither/Foundry) intégré CI.
- Bug bounty ouvert 2 semaines avant lancement mainnet.
- Procédures incident : playbooks pour gel d’un pool, blocage address, rollback config.

## 10. Observabilité & monitoring
- Logs JSON vers Elastic/Datadog (niveau info/error, corrélation tx_hash).
- Metrics Prometheus : `indexer_sync_lag_seconds`, `points_job_duration_ms`, `api_request_count`.
- Alertes : dérive TWAP vs spot > 2 %, chute TVL > 20 % en 1 h, absence events > 10 min.
- Dashboard Grafana partagé avec multisig + équipe ops.

## 11. Livrables & critères d’acceptation Phase 1
| Livrable | Description | Critères d’acceptation |
| --- | --- | --- |
| Spécification fonctionnelle | User stories détaillées, workflows swap/LP/referral/points | Validée par produit & tech lead, ambiguïtés résolues |
| Architecture technique | Diagrammes composants, flux, dépendances | Cohérence avec contraintes HyperEVM, modifiabilité prouvée |
| Modèle de données & API | Schémas DB, endpoints REST/GraphQL décrits | Revue backend validée, prête pour implémentation |
| Plan tests & sécurité | Liste tests unitaires/fuzz, checklist sécurité | Validation security lead, intégrable CI |
| Backlog Phase 2 | Epic + tickets pour développement contrats | Priorisé, estimations initiales faites |

## 12. Étapes suivantes & questions ouvertes
1. Revue stakeholder (produit, tech, sécurité) → incorporer feedbacks.
2. Définir spécification API (OpenAPI + schémas réponses) et DB détaillée (migrations) – livrable Phase 1.1.
3. Lister dépendances externes (RPC providers, infra monitoring) et budgets associés.
4. Questions ouvertes :
   - Stratégie de pricing USD (oracle interne vs externes) pour le dashboard ?
   - Outils d’authentification admin (SSO vs clé API) ?
   - Besoin d’un mode sandbox pour partenaires avant lancement public ?

Ce document servira de base unique pour entamer Phase 2 (contrats) dès validation.

