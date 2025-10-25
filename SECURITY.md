# Syntra Security Program

Syntra adopte une approche "security-by-design" pour le déploiement du DEX sur HyperEVM.

## Contacts
- security@syntra.xyz (PGP disponible sur demande)
- Signal +33 7 00 00 00 00 (incident response)

## Réception des vulnérabilités
- Merci de soumettre les rapports via e-mail chiffré ou via la plateforme de bug bounty annoncée lors du lancement.
- SLA :
  - Accusé de réception < 24h
  - Remédiation des vulnérabilités critiques < 72h

## Périmètre
- Contrats intelligents Syntra (factory, pools, router, registry, fee vault, LP token)
- Indexer Node.js & API REST
- Frontend web (Vite + React)

## Processus
1. Les vulnérabilités sont reproduites dans un environnement isolé.
2. Un patch est développé et soumis à revue croisée.
3. Des tests (unitaires, fuzzing, intégration) sont exécutés avant déploiement.
4. Le multisig Syntra approuve les déploiements en production.

## Clés PGP
- La clé publique sera publiée sur https://syntra.xyz/security lors du lancement public.

Merci de contribuer à la sécurité de l'écosystème HyperEVM !
