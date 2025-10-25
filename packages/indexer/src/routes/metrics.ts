import type { Request, Response } from 'express';
import express from 'express';
import { MetricsService } from '../services/metricsService.js';

export function createMetricsRouter(metricsService: MetricsService) {
  const router = express.Router();

  router.get('/metrics', async (_req: Request, res: Response) => {
    const metrics = await metricsService.getMetrics();
    res.json(metrics);
  });

  router.get('/leaderboard', async (req: Request, res: Response) => {
    const limit = req.query.limit ? Number(req.query.limit) : undefined;
    const leaderboard = await metricsService.getLeaderboard(limit);
    res.json({ entries: leaderboard });
  });

  router.get('/distribution/today', (_req: Request, res: Response) => {
    const breakdown = metricsService.computeTodayDistribution(new Date());
    res.json(breakdown);
  });

  return router;
}
