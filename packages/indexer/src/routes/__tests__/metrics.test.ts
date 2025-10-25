import express from 'express';
import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createMetricsRouter } from '../metrics.js';
import type { MetricsService } from '../../services/metricsService.js';

const mockService: Pick<MetricsService, 'getMetrics' | 'getLeaderboard' | 'computeTodayDistribution'> = {
  getMetrics: vi.fn(async () => ({ tvlUsd: 1, volume24hUsd: 2, protocolFeesUsd: 3 })),
  getLeaderboard: vi.fn(async () => [{ address: '0xabc', points: 100 }]),
  computeTodayDistribution: vi.fn(() => ({ total: 1, lp: 0.7, swappers: 0.25, referrals: 0.05 }))
};

describe('metrics router', () => {
  it('returns metrics payload', async () => {
    const app = express().use('/api', createMetricsRouter(mockService as MetricsService));
    const res = await request(app).get('/api/metrics');
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ tvlUsd: 1, volume24hUsd: 2, protocolFeesUsd: 3 });
  });

  it('returns leaderboard payload', async () => {
    const app = express().use('/api', createMetricsRouter(mockService as MetricsService));
    const res = await request(app).get('/api/leaderboard');
    expect(res.status).toBe(200);
    expect(res.body.entries).toHaveLength(1);
  });

  it('returns distribution payload', async () => {
    const app = express().use('/api', createMetricsRouter(mockService as MetricsService));
    const res = await request(app).get('/api/distribution/today');
    expect(res.status).toBe(200);
    expect(res.body.total).toBe(1);
  });
});
