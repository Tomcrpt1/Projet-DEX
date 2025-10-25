import express from 'express';
import helmet from 'helmet';
import pinoHttp from 'pino-http';
import { env } from './config/env.js';
import { logger } from './config/logger.js';
import { pgPool } from './db/pool.js';
import { createMetricsRouter } from './routes/metrics.js';
import { MetricsService } from './services/metricsService.js';
import { PoolEventListener } from './ingestion/listener.js';
import { DEFAULT_SLICES } from './points/distribution.js';

async function bootstrap() {
  const app = express();
  app.use(helmet());
  app.use(express.json());
  app.use(pinoHttp({ logger }));

  const distributionConfig = {
    baseEmission: 10_000_000,
    startDate: new Date(env.START_DATE),
    decayRate: 0.03,
    slices: DEFAULT_SLICES
  } as const;

  const metricsService = new MetricsService(pgPool, {
    baseEmission: distributionConfig.baseEmission,
    startDate: distributionConfig.startDate,
    decayRate: distributionConfig.decayRate
  });

  app.use('/api', createMetricsRouter(metricsService));

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  const listener = new PoolEventListener();
  listener.start().catch((error) => {
    logger.error({ err: error }, 'failed to start pool listener');
    process.exitCode = 1;
  });

  const server = app.listen(env.PORT, () => {
    logger.info({ port: env.PORT }, 'indexer listening');
  });

  const shutdown = async () => {
    logger.info('shutting down');
    server.close();
    await pgPool.end();
  };

  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
}

bootstrap().catch((error) => {
  logger.error({ err: error }, 'bootstrap failure');
  process.exit(1);
});
