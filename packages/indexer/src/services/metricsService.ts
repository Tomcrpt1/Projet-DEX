import { Pool } from 'pg';
import { breakdownEmission, computeEmission, DistributionConfig, DEFAULT_SLICES } from '../points/distribution.js';

export interface LeaderboardEntry {
  address: string;
  points: number;
}

export interface MetricsResponse {
  tvlUsd: number;
  volume24hUsd: number;
  protocolFeesUsd: number;
}

export class MetricsService {
  constructor(private readonly pool: Pool, private readonly distributionConfig: DistributionConfig) {}

  async getMetrics(): Promise<MetricsResponse> {
    const client = await this.pool.connect();
    try {
      const { rows } = await client.query(
        `SELECT SUM(tvl_usd) AS tvl, SUM(volume_24h_usd) AS volume, SUM(protocol_fees_usd) AS fees FROM pool_metrics_daily WHERE bucket_date = CURRENT_DATE`
      );
      const row = rows[0] ?? {};
      return {
        tvlUsd: Number(row.tvl ?? 0),
        volume24hUsd: Number(row.volume ?? 0),
        protocolFeesUsd: Number(row.fees ?? 0)
      };
    } finally {
      client.release();
    }
  }

  async getLeaderboard(limit = 20): Promise<LeaderboardEntry[]> {
    const client = await this.pool.connect();
    try {
      const { rows } = await client.query(
        `SELECT participant AS address, points FROM points_leaderboard ORDER BY points DESC LIMIT $1`,
        [limit]
      );
      return rows.map((row) => ({ address: row.address as string, points: Number(row.points ?? 0) }));
    } finally {
      client.release();
    }
  }

  computeTodayDistribution(referenceDate: Date = new Date()) {
    const totalEmission = computeEmission(this.distributionConfig, referenceDate);
    return breakdownEmission(totalEmission, DEFAULT_SLICES);
  }
}
