import { useDistribution, useLeaderboard, useMetrics } from '../lib/hooks.js';

export function PointsPanel() {
  const { data: metrics } = useMetrics();
  const { data: distribution } = useDistribution();
  const { data: leaderboard } = useLeaderboard();

  return (
    <aside className="flex h-full flex-col gap-6 rounded-2xl border border-slate-800 bg-slate-900/60 p-6">
      <section>
        <h2 className="text-lg font-semibold">Protocol metrics</h2>
        <dl className="mt-4 space-y-3 text-sm">
          <MetricRow label="TVL" value={formatUsd(metrics?.tvlUsd)} />
          <MetricRow label="Volume (24h)" value={formatUsd(metrics?.volume24hUsd)} />
          <MetricRow label="Protocol fees" value={formatUsd(metrics?.protocolFeesUsd)} />
        </dl>
      </section>
      <section>
        <h2 className="text-lg font-semibold">Distribution du jour</h2>
        <dl className="mt-4 space-y-3 text-sm">
          <MetricRow label="Total" value={formatNumber(distribution?.total)} />
          <MetricRow label="LPs" value={formatNumber(distribution?.lp)} />
          <MetricRow label="Swappers" value={formatNumber(distribution?.swappers)} />
          <MetricRow label="Referrals" value={formatNumber(distribution?.referrals)} />
        </dl>
      </section>
      <section className="flex-1">
        <h2 className="text-lg font-semibold">Leaderboard</h2>
        <div className="mt-4 space-y-3 text-sm">
          {leaderboard?.entries?.map((entry, index) => (
            <div key={entry.address} className="flex items-center justify-between rounded-lg bg-slate-950 px-3 py-2">
              <span className="text-slate-400">#{index + 1}</span>
              <span className="font-mono text-xs text-slate-300">{shortAddress(entry.address)}</span>
              <span className="font-semibold">{formatNumber(entry.points)}</span>
            </div>
          )) ?? <p className="text-slate-500">No entries yet.</p>}
        </div>
      </section>
    </aside>
  );
}

function formatUsd(value?: number) {
  if (value === undefined) return '—';
  return new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 }).format(value);
}

function formatNumber(value?: number) {
  if (value === undefined) return '—';
  return new Intl.NumberFormat('en-US', { maximumFractionDigits: 0 }).format(value);
}

function shortAddress(address: string) {
  if (address.length <= 10) return address;
  return `${address.slice(0, 6)}…${address.slice(-4)}`;
}
