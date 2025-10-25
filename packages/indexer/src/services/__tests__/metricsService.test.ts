import { describe, expect, it, vi, beforeEach } from 'vitest';
import type { Pool, PoolClient } from 'pg';
import { MetricsService } from '../metricsService.js';

const mockClient: PoolClient = {
  query: vi.fn(),
  release: vi.fn(),
  on: vi.fn(),
  once: vi.fn(),
  removeListener: vi.fn(),
  off: vi.fn(),
  end: vi.fn()
} as unknown as PoolClient;

const mockPool: Pool = {
  connect: vi.fn(() => Promise.resolve(mockClient))
} as unknown as Pool;

const config = {
  baseEmission: 10_000_000,
  startDate: new Date('2024-01-01T00:00:00Z'),
  decayRate: 0.03
};

describe('MetricsService', () => {
  beforeEach(() => {
    (mockClient.query as unknown as ReturnType<typeof vi.fn>).mockReset();
    (mockClient.release as unknown as ReturnType<typeof vi.fn>).mockReset();
  });

  it('returns aggregated metrics', async () => {
    (mockClient.query as unknown as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
      rows: [
        { tvl: '100', volume: '50', fees: '5' }
      ]
    });

    const service = new MetricsService(mockPool, config);
    const metrics = await service.getMetrics();
    expect(metrics).toEqual({ tvlUsd: 100, volume24hUsd: 50, protocolFeesUsd: 5 });
  });

  it('falls back to zeroes without rows', async () => {
    (mockClient.query as unknown as ReturnType<typeof vi.fn>).mockResolvedValueOnce({ rows: [] });
    const service = new MetricsService(mockPool, config);
    const metrics = await service.getMetrics();
    expect(metrics).toEqual({ tvlUsd: 0, volume24hUsd: 0, protocolFeesUsd: 0 });
  });

  it('returns leaderboard data', async () => {
    (mockClient.query as unknown as ReturnType<typeof vi.fn>).mockResolvedValueOnce({
      rows: [
        { address: '0x1', points: '12' }
      ]
    });

    const service = new MetricsService(mockPool, config);
    const leaderboard = await service.getLeaderboard(10);
    expect(leaderboard).toEqual([{ address: '0x1', points: 12 }]);
  });
});
