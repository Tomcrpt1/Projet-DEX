import { useMemo, useState } from 'react';
import { ApiProvider } from '../lib/apiContext.js';
import { Layout } from '../components/Layout.js';
import { PointsPanel } from '../components/PointsPanel.js';
import { SwapCard } from '../components/SwapCard.js';
import { PoolsTable } from '../components/PoolsTable.js';

export default function App() {
  const [apiHost, setApiHost] = useState<string>(import.meta.env.VITE_INDEXER_URL ?? 'http://localhost:3001/api');

  const contextValue = useMemo(
    () => ({ apiHost, setApiHost }),
    [apiHost]
  );

  return (
    <ApiProvider value={contextValue}>
      <Layout>
        <div className="grid gap-6 lg:grid-cols-[2fr_1fr]">
          <div className="space-y-6">
            <SwapCard />
            <PoolsTable />
          </div>
          <PointsPanel />
        </div>
      </Layout>
    </ApiProvider>
  );
}
