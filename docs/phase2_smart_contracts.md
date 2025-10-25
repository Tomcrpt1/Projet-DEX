# Syntra Phase 2 – Smart Contracts Implementation Plan

Document de travail pour organiser le développement, les tests et la livraison des smart contracts Syntra sur HyperEVM, en s'appuyant sur la conception validée en Phase 1.

## 1. Objectifs & périmètre
- Implémenter l'ensemble des contrats AMM (factory, pools volatiles & stables, router) avec compatibilité HyperEVM.
- Développer les modules auxiliaires : coffre de trésorerie, registre de configuration, contrôles de blocklist.
- Préparer les hooks et événements nécessaires au système de points off-chain et à l'indexer Node.js.
- Fournir scripts de déploiement/configuration et une suite de tests exhaustive (unitaires, fuzzing, propriétés).

## 2. Stack & conventions
- **Framework** : Foundry (forge) pour compilation, tests et scripts ; compatibilité Hardhat via ABI/TypeChain facultative.
- **Langage** : Solidity ^0.8.21 (support natif HyperEVM, évite SafeMath).
- **Organisation** : monorepo `contracts/` avec sous-répertoires par module (`factory`, `pools`, `router`, `utils`, `mocks`).
- **Standards** :
  - ERC-20 minimal pour tokens tests/mocks.
  - Interfaces IUniswapV2/IStableSwap inspirées de Solidly/Aerodrome (ve(3,3)).
  - Utilisation de bibliothèques `solmate`/`openzeppelin` uniquement si nécessaires (licences compatibles, version verrouillée).
- **Sécurité** : activer `forge fmt`, `forge coverage`, analyses `slither`, `forge inspect` dans CI.

## 3. Architecture des contrats
### 3.1 SyntraFactory
- Rôle : déployer et référencer les pools (volatiles et stables), maintenir whitelist des tokens, émettre events `PoolCreated`.
- Paramètres : addresses router, fee vault, config registry (injectées via constructeur ou setters restreints multisig).
- Fonctions clés :
  - `createPool(address token0, address token1, bool stable, uint256 amplification)` → déploie proxy minimal.
  - `setWhitelist(address token, bool status)`.
  - `setRouter(address router)` (multisig only).
  - `getPool(address tokenA, address tokenB, bool stable)`.
- Contraintes : empêcher duplication de pool, vérifier whitelist, limiter amplification range.

### 3.2 SyntraPool (volatile)
- Invariant : `reserve0 * reserve1 = k`.
- Fonctionnalités :
  - `swap`, `mint`, `burn`, `skim`, `sync`.
  - TWAP interne via cumul de prix (`price0CumulativeLast`, `price1CumulativeLast`, `blockTimestampLast`).
  - Frais : 0,3 % appliqués sur montant entrant ; 0,25 % vers pool (LP), 0,05 % vers fee vault (via `protocolFee`).
- Sécurité :
  - Vérification blocklist via `SyntraConfigRegistry`.
  - Protection contre reentrancy (`nonReentrant`).
  - Garder compatibilité `permit` (EIP-2612) pour LP tokens (ERC-20).

### 3.3 SyntraStablePool
- Inspiré de Curve/Solidly : invariant basé sur coefficient d'amplification `A`.
- Support 2 tokens (extension future possible).
- Fonctions : `getAmountOut`, `swap`, `mint`, `burn`, `derivative` pour TWAP.
- Frais et distribution identiques aux pools volatiles.
- Gestion `A` : paramètre stocké dans config registry, possibilité d'ajustement progressif (ramp A) par multisig.

### 3.4 SyntraRouter
- Interface unique pour utilisateurs.
- Fonctions : `swapExactTokensForTokens`, `swapTokensForExactTokens`, `addLiquidity`, `removeLiquidity`, `quoteAddLiquidity`, `quoteRemoveLiquidity`.
- Support `permit` pour approuver tokens et LP tokens en une transaction.
- Validation slippage via paramètres utilisateur, renvoi de structure `SwapResult` pour front.
- Utilise registry pour vérifier blocklist et récupérer fees configurables.

### 3.5 SyntraFeeVault
- Reçoit part trésorerie des frais (0,05 %).
- Stockage par token, retrait restreint au multisig.
- Events `FeeAccrued`, `FeeWithdrawn`.

### 3.6 SyntraConfigRegistry
- Stocke paramètres dynamiques : fees BPS, boosts points, TWAP window, blocklist, address indexer (pour futur oracles).
- Fonctions : `updateFees`, `updateBoosts`, `updateBlocklist`, `setFeeRecipient`.
- Events pour synchronisation off-chain (`FeesUpdated`, `BoostsUpdated`, `BlocklistUpdated`).
- Rôles : multisig (admin), automation bot (optionnel pour ramp A).

### 3.7 Points hooks & events
- Pools émettent events enrichis :
  - `Swap(address indexed sender, address indexed to, uint256 amountIn, uint256 amountOut, uint256 feeAmount)`.
  - `LiquidityChanged(address indexed provider, uint256 liquidity, bool added, uint256 feeGrowth)`.
- Router émet `ReferralUsed(address indexed referrer, address indexed trader, uint256 amountIn)` pour indexer.
- Config registry expose view `getPointBoostInfo(uint256 timestamp)` pour simplifier calcul off-chain.

## 4. Plan de développement
| Sprint | Durée | Objectifs clés | Deliverables |
| --- | --- | --- | --- |
| S1 | 1 semaine | Bootstraper repo Foundry, bases factory + LP token ERC-20 | Contrats `SyntraFactory`, `SyntraLPToken`, tests unitaires de base |
| S2 | 1 semaine | Implémentation `SyntraPool` (volatile) + tests swap/liquidity + TWAP | Contrat complet + tests unitaires/fuzz sur invariant |
| S3 | 1,5 semaine | Implémentation `SyntraStablePool` + algorithmes amplification | Contrat stable + tests differential vs modèle python |
| S4 | 1 semaine | `SyntraRouter`, intégration blocklist/config, events points | Tests intégrés sur flux swap/add/remove |
| S5 | 0,5 semaine | `SyntraFeeVault`, `SyntraConfigRegistry`, scripts déploiement | Scripts Foundry, tests accès multisig |
| S6 | 1 semaine | Hardening sécurité : fuzz, invariant tests, revue interne | Rapport couverture, checklists sécurité |

## 5. Tests & validation
- **Unitaires** : couvrir chaque fonction publique/critique, scénarios fees, blocklist, TWAP.
- **Fuzzing** : utilisation `forge fuzz` pour swaps aléatoires, ajout/suppression liquidité, ramp A stable.
- **Property-based** : 
  - Conservation invariant `k` (volatile).
  - Stabilité invariant stables (dérivée ≤ epsilon).
  - Fees accumulées = somme fees LP + trésor.
- **Tests différenciés** : script Python (ou Foundry cheatcodes) pour comparer stable swap vs référence (Curve math) sur grilles inputs.
- **Gas benchmarking** : `forge snapshot` pour mesurer swap/add/remove et définir budgets.

## 6. Scripts & configuration
- `script/Deploy.s.sol` : déployer factory, router, config registry, fee vault (adresses injectées via `.env`).
- `script/Configure.s.sol` : whitelister tokens, créer pools initiaux, définir fees, boosts.
- `script/Upgrade.s.sol` : pattern pour modifier params (A, blocklist) via multisig.
- `.env` attendu :
  - `RPC_URL`, `PRIVATE_KEY`, `MULTISIG_ADDRESS`, `TREASURY_ADDRESS`.
  - `INIT_TOKENS_JSON` (liste tokens, symboles, decimals).
  - `INITIAL_POOLS_JSON` (paires, type stable/volatile, amplification).

## 7. Intégration indexer & frontend
- Fournir ABI JSON + addresses via artefacts `out/` et script export `npm run export-abis` (Node script).
- Documenter events et fonctions read pour indexer (`getReserves`, `getTWAP`, `getBoostInfo`).
- Définir interface TypeScript `contracts/abis/*.json` consommée par frontend.
- Maintenir compatibilité `multicall` pour agrégations rapide (TVL, APY).

## 8. Sécurité & conformité
- Checklists :
  - Pas de `delegatecall` non contrôlé.
  - Utilisation `openzeppelin` `ReentrancyGuard`, `Pausable` pour cas d'urgence (bloquer swap/pools).
  - Limiter precision pour éviter overflow/underflow.
  - Vérifier blocklist avant toute action user-facing.
- Intégrer `slither` et `forge fmt` dans CI.
- Préparer rapport audit interne :
  - Résumé architecture, surfaces d'attaque.
  - Liste findings + résolutions.

## 9. Critères d'acceptation Phase 2
- Tous les contrats déployables sur testnet HyperEVM via scripts Foundry.
- Suite de tests (unitaires + fuzz) verte, couverture > 90 % sur modules critiques.
- Rapport de sécurité interne signé (checklist complète, issues résolues).
- ABIs/artefacts exportés et documentés pour indexer/frontend.
- Documentation technique mise à jour (`docs/phase2_smart_contracts.md`, README dev).

## 10. Backlog détaillé (epics & tickets)
### Epic 1 – Base contracts & infrastructure
- Ticket 1.1 : Initialiser projet Foundry, config solidity, scripts de base.
- Ticket 1.2 : Implémenter `SyntraLPToken` (ERC-20 + permit).
- Ticket 1.3 : Implémenter `SyntraFactory` + tests duplication/whitelist.

### Epic 2 – Pools & TWAP
- Ticket 2.1 : Contrat `SyntraPool` avec fees et TWAP cumulatif.
- Ticket 2.2 : Tests unitaires/fuzz invariants volatiles.
- Ticket 2.3 : Implémenter `SyntraStablePool` + math amplification.
- Ticket 2.4 : Script de comparaison stable vs modèle Python.

### Epic 3 – Router & intégrations
- Ticket 3.1 : Développer `SyntraRouter` avec swap/liquidity.
- Ticket 3.2 : Intégrer blocklist/config registry.
- Ticket 3.3 : Implémenter events referral/points.

### Epic 4 – Modules auxiliaires
- Ticket 4.1 : Développer `SyntraFeeVault` + tests accès.
- Ticket 4.2 : Développer `SyntraConfigRegistry` + blocklist/boosts.
- Ticket 4.3 : Scripts de déploiement/configuration.

### Epic 5 – Qualité & sécurité
- Ticket 5.1 : Configurer CI (forge test/coverage/slither).
- Ticket 5.2 : Rédiger rapport audit interne + threat model.
- Ticket 5.3 : Préparer checklists bug bounty + guidelines multisig.

## 11. Prochaines étapes
1. Valider ce plan avec parties prenantes (produit, tech, sécurité).
2. Allouer ressources (dev Solidity, audit interne) et dates pour chaque sprint.
3. Lancer Epic 1 avec setup Foundry et scaffolding contracts.

## État d'avancement (mise à jour)
- ✅ Factory opérationnelle (pools volatils et stables) + registres/config déjà en place.
- ✅ Pools volatils implémentés (quotes, fees, blocklist) et couverts par tests Foundry.
- ✅ Pool stable 2-actifs avec amplification, fonctions de quote et accumulation des frais.
- ✅ Router utilisateur (swaps exacts/ciblés, add/remove liquidity, events referrals) + tests d'intégration.
- ⏳ Rester à implémenter : points off-chain, indexer Node.js, scripts de configuration complets et tests fuzz.

