# Syntra Phase 3 – Scripts & Infrastructure Implementation Plan

Document de travail pour organiser la livraison des scripts de déploiement, de l'indexation off-chain et de l'infrastructure CI/CD nécessaires à l'exploitation de Syntra sur HyperEVM.

## 1. Objectifs & périmètre
- Industrialiser le déploiement des contrats (testnet/mainnet HyperEVM) avec paramètres injectés via `.env`.
- Développer l'indexer Node.js pour les métriques TVL/volume/points et les APIs consumables par le frontend.
- Mettre en place la chaîne CI/CD garantissant lint/tests des contrats, du backend et la publication des artefacts.
- Préparer l'observabilité (logs, alerting) et les sauvegardes indispensables avant le lancement public.

## 2. Stack & conventions
- **Scripts on-chain** : Foundry (forge script) + `dotenv` pour charger les variables d'environnement.
- **Indexer** : Node.js 20, TypeScript, framework `nestjs` ou `express` léger, ORM Prisma pour persistance PostgreSQL.
- **Queue/Workers** : BullMQ + Redis pour traiter événements et calculs batch (points quotidiens).
- **Infra** : Docker Compose pour développement local, Terraform + Ansible (optionnel) pour environnements managés.
- **CI/CD** : GitHub Actions (ou équivalent) avec workflows séparés (contrats, indexer, frontend), secrets gérés via vault.

## 3. Architecture scripts & services
### 3.1 Pipeline de déploiement contrats
- Scripts Foundry `Deploy.s.sol`, `Configure.s.sol`, `Upgrade.s.sol` orchestrés via `make` ou `pnpm` tasks.
- Fichier `deployments/<network>.json` généré automatiquement contenant addresses, block de déploiement, ABI hash.
- Support dry-run (simulate) avant envoi on-chain, logs détaillés avec checksum des paramètres.

### 3.2 Indexer Node.js
- **Ingestion** :
  - Listener `ethers.js` sur events `Swap`, `LiquidityChanged`, `ReferralUsed`, `FeesUpdated`.
  - Ingestion batch via `getLogs` pour rattraper historique (pagination par block).
- **Stockage** :
  - Tables `pools`, `pool_metrics_daily`, `swaps`, `liquidity_events`, `referrals`, `points_distribution`.
  - Calculs TVL en USD : agrégation des réserves + prix TWAP off-chain.
- **Services** :
  - Cron journalière pour distribuer 10M points en respectant boosts et décroissance.
  - API REST/GraphQL pour le frontend (`/metrics/tvl`, `/points/leaderboard`, `/pools`).
  - Websocket (optionnel) pour updates temps réel de volume et leaderboard.
- **Sécurité** : rate limiting, authentification par clé API pour endpoints admin (ex: recalcul points).

### 3.3 Observabilité & monitoring
- Centralisation logs via `pino` + export vers Loki/ELK.
- Healthchecks `/health` et `/ready` exposés par l'indexer.
- Dashboards Grafana : latence ingestion, backlog jobs, TVL/volume, alertes anomalies points.
- Alerting (PagerDuty/Slack) pour : échec de cron journalière, retard > 10 min sur ingestion, TVL en chute > 20 %.

### 3.4 Gestion des secrets et configuration
- `.env` segmenté par environnement (`.env.local`, `.env.testnet`, `.env.mainnet`) jamais committés.
- Variables partagées via gestionnaire de secrets (Vault, Doppler). Export JSON pour scripts Foundry et indexer.
- Format standardisé `config/environments/<env>.json` consommé par scripts et backend.

## 4. Plan de développement
| Sprint | Durée | Objectifs clés | Livrables |
| --- | --- | --- | --- |
| S1 | 1 semaine | Structurer repo scripts + config `.env`, dockeriser PostgreSQL/Redis | `scripts/` + `docker-compose.yml`, documentation setup |
| S2 | 1 semaine | Implémenter scripts Foundry de déploiement/configuration + tests dry-run | Scripts opérationnels, fixtures `deployments/testnet.json` |
| S3 | 1,5 semaine | Développer indexer (ingestion, stockage, API) + tests unitaires/integration | Service Node.js avec tests >80 % couverture |
| S4 | 1 semaine | Mettre en place jobs points & cron, calcul boosts, décroissance | Services BullMQ, scripts recalcul, tests end-to-end |
| S5 | 0,5 semaine | CI/CD (GitHub Actions), lint/format, publish artefacts (ABI, docs API) | Workflows CI, badge status README |
| S6 | 0,5 semaine | Observabilité & monitoring (dashboards, alerting) | Dashboards Grafana, scripts provisioning |

## 5. Tests & validation
- **Scripts Foundry** : `forge script --fork-url $RPC_URL --broadcast` sur testnet, assertions via cheatcodes.
- **Indexer** : tests unitaires (Jest) sur calcul points, API, résilience boost/décroissance.
- **Tests d'intégration** : environnement dockerisé reproduisant HyperEVM testnet (anvil fork) + indexer + frontend stub.
- **Load testing** : k6/Artillery simulant 100 swaps/minute et recalcul points pour valider dimensionnement.
- **CI checks** : lint (`pnpm lint`), format (`pnpm format:check`), tests (`pnpm test`), sécurité (`npm audit --production`).

## 6. Livrables clés
- `scripts/` : scripts Foundry + README explicatif.
- `deployments/` : artefacts JSON (testnet/mainnet) + diff auto entre versions.
- `packages/indexer/` : service Node.js avec documentation API (OpenAPI/Swagger).
- `infrastructure/` : docker-compose, Terraform, playbooks Ansible (si retenus).
- `monitoring/` : dashboards Grafana, alerts JSON/YAML.

## 7. Gestion des risques & mitigations
- **Retard ingestion** : mettre en place reprocessing automatique + monitoring backlog.
- **Corruption base** : backups horaires PostgreSQL (pg_dump) + stockage S3 chiffré.
- **Secrets exposés** : rotation automatique, scans `trufflehog` dans CI.
- **Déploiement raté** : dry-run obligatoire, validation multisig, plan de rollback documenté.
- **Charge élevée** : scaler horizontalement workers BullMQ, activer read replicas PostgreSQL.

## 8. Critères d'acceptation
- Déploiement complet reproductible (testnet → mainnet) via un seul `make deploy` ou équivalent.
- Indexer fournissant métriques TVL/volume/points en quasi temps réel (< 2 minutes de retard).
- CI/CD en place avec statut vert sur lint/tests pour contrats + indexer + frontend stub.
- Observabilité opérationnelle : dashboards actifs, alertes testées, runbook incident publié.


## Mise à jour (2025-10-25)
- Service indexer disponible dans `packages/indexer` avec API REST et tests Vitest.
- `docker-compose.yml` orchestre Postgres, Redis et l'indexer.
- `.env.example` documente toutes les variables nécessaires.
