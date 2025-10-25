import { Settings2 } from 'lucide-react';
import { useState } from 'react';
import { useApiContext } from '../lib/apiContext.js';

export function Layout({ children }: { children: React.ReactNode }) {
  const { apiHost, setApiHost } = useApiContext();
  const [isOpen, setIsOpen] = useState(false);

  return (
    <div className="min-h-screen bg-slate-950 text-slate-100">
      <header className="border-b border-slate-800 bg-slate-900/70 backdrop-blur">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
          <div>
            <h1 className="text-2xl font-semibold text-syntra-primary">Syntra</h1>
            <p className="text-sm text-slate-400">HyperEVM ve(3,3) AMM</p>
          </div>
          <button
            type="button"
            className="flex items-center gap-2 rounded-lg border border-slate-700 px-3 py-2 text-sm hover:border-syntra-primary"
            onClick={() => setIsOpen((state) => !state)}
          >
            <Settings2 className="h-4 w-4" />
            Settings
          </button>
        </div>
      </header>
      {isOpen && (
        <div className="border-b border-slate-800 bg-slate-900/80">
          <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-3 text-sm">
            <label className="flex flex-col gap-1 text-slate-300">
              Indexer API base URL
              <input
                className="rounded border border-slate-700 bg-slate-950 px-3 py-2 text-slate-100"
                value={apiHost}
                onChange={(event) => setApiHost(event.target.value)}
              />
            </label>
          </div>
        </div>
      )}
      <main className="mx-auto max-w-6xl px-6 py-8">{children}</main>
    </div>
  );
}
