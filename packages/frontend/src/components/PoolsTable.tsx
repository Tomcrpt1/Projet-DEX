const POOLS = [
  { pair: 'HUSD / USDC', type: 'Stable', apr: '18.4%', tvl: '$1.2M' },
  { pair: 'WETH / HUSD', type: 'Volatile', apr: '12.1%', tvl: '$2.8M' },
  { pair: 'HYPER / WETH', type: 'Volatile', apr: '22.6%', tvl: '$950k' }
];

export function PoolsTable() {
  return (
    <section className="rounded-2xl border border-slate-800 bg-slate-900/60 p-6">
      <header className="mb-4 flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold">Pools</h2>
          <p className="text-sm text-slate-400">Ajouter ou retirer de la liquidité sur HyperEVM</p>
        </div>
        <a
          href="https://hyperliquid.xyz"
          target="_blank"
          rel="noreferrer"
          className="rounded-lg border border-slate-700 px-4 py-2 text-sm hover:border-syntra-primary"
        >
          Explorer
        </a>
      </header>
      <table className="w-full table-fixed border-separate border-spacing-y-2 text-left text-sm">
        <thead className="text-slate-400">
          <tr>
            <th className="px-3 py-2">Pool</th>
            <th className="px-3 py-2">Type</th>
            <th className="px-3 py-2 text-right">APR</th>
            <th className="px-3 py-2 text-right">TVL</th>
          </tr>
        </thead>
        <tbody>
          {POOLS.map((pool) => (
            <tr key={pool.pair} className="rounded-lg bg-slate-950">
              <td className="px-3 py-3 font-medium">{pool.pair}</td>
              <td className="px-3 py-3 text-slate-400">{pool.type}</td>
              <td className="px-3 py-3 text-right">{pool.apr}</td>
              <td className="px-3 py-3 text-right">{pool.tvl}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
