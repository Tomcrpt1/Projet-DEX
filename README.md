# Syntra DEX

Documentation et implémentation du DEX Syntra sur HyperEVM.

## Structure

- `docs/` — documents de planification par phase.
- `src/` — smart contracts Solidity (Foundry) : registre de configuration, coffre de frais, factory, pools volatils/stables et router.
- `script/` — scripts de déploiement Foundry basés sur les variables d'environnement.
- `packages/indexer/` — service Node.js (TypeScript) pour l'indexation off-chain, l'API REST et la distribution des points.
- `packages/frontend/` — application Vite + React pour l'interface utilisateur (swap, pools, dashboard points).
- `monitoring/` — playbook d'observabilité et d'alerting.
- `docker-compose.yml` — stack locale Postgres + Redis + indexer.

## Prérequis

- [Foundry](https://book.getfoundry.sh/getting-started/installation) (`forge`, `cast`).
- [Node.js 20+](https://nodejs.org/) et npm/pnpm pour l'indexer et le frontend.
- Docker (optionnel) pour lancer l'environnement complet (`docker compose up`).

## Configuration

1. Copier `.env.example` en `.env` et renseigner les variables :
   ```bash
   cp .env.example .env
   ```
2. Charger l'environnement avant d'exécuter les scripts `forge script` ou de démarrer l'indexer/frontend.

## Contrats (Foundry)

Installation des dépendances et exécution des tests :
```bash
forge install
forge test
```

Le dossier `script/` contient `DeployConfig.s.sol` pour déployer le registre et le coffre de frais :
```bash
forge script script/DeployConfig.s.sol --rpc-url "$RPC_URL" --broadcast --verify
```

## Indexer (Phase 3)

```bash
cd packages/indexer
npm install
npm run lint
npm run test
npm run dev
```

L'indexer expose :
- `GET /health`
- `GET /api/metrics`
- `GET /api/leaderboard?limit=20`
- `GET /api/distribution/today`

Pour l'exécuter via Docker Compose :
```bash
docker compose up --build indexer
```

## Frontend (Phase 4)

```bash
cd packages/frontend
npm install
npm run lint
npm run test
npm run dev
```

Le frontend lit `VITE_INDEXER_URL` depuis `.env` (ex : `http://localhost:3001/api`).

## Sécurité & Observabilité (Phase 5)

- Voir `SECURITY.md` pour la politique de divulgation responsable.
- Voir `monitoring/README.md` pour les dashboards et alertes recommandés.

Toutes les adresses déployées et secrets doivent être fournis via des variables d'environnement — aucune adresse n'est hardcodée dans les contrats ou services.
