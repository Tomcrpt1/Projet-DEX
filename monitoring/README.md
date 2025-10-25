# Syntra Monitoring Playbook

## Observability Stack
- **Logs** : expédiés via Pino vers Loki (ou Elastic). Exemple d'export : `docker-compose logs indexer | loki-push`.
- **Metrics** : exporter Prometheus (en cours) – pour la V1, les métriques clés sont TVL, volume, backlog BullMQ.
- **Alerting** : intégration PagerDuty/Slack via webhooks.

## Dashboards essentiels
- Latence ingestion events (p50/p95)
- Points distribués par jour vs attendu
- Health des workers BullMQ (jobs en erreur)
- Disponibilité API frontend (probe HTTP)

## Alertes recommandées
| Nom | Condition | Canal |
| --- | --- | --- |
| `syntra-cron-missed` | Aucun job `points-distribution` exécuté depuis 24h | PagerDuty |
| `syntra-backlog-high` | > 1 000 jobs en file `ingestion` pendant 10 min | Slack #alerts |
| `syntra-tvl-drop` | TVL ↓ de 20 % en 1h | Slack #ops |

## Runbooks
- **Cron manquant** : relancer le worker `points-scheduler`, vérifier Redis, rejouer les jobs.
- **TVL drop** : confirmer via on-chain explorer, informer la communauté, analyser les sorties de liquidité.
- **Indexer down** : redeployer via CI, vérifier secrets `.env`, contacter le multisig si incident majeur.
