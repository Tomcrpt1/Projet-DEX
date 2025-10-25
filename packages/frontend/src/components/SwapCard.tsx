import { useState } from 'react';
import { ArrowDownUp } from 'lucide-react';

const TOKENS = [
  { symbol: 'HUSD', name: 'Hyper USD' },
  { symbol: 'USDC', name: 'USD Coin' },
  { symbol: 'WETH', name: 'Wrapped Ether' },
  { symbol: 'HYPER', name: 'Hyperliquid' }
];

export function SwapCard() {
  const [inputToken, setInputToken] = useState('HUSD');
  const [outputToken, setOutputToken] = useState('WETH');
  const [amount, setAmount] = useState('');

  const flipTokens = () => {
    setInputToken(outputToken);
    setOutputToken(inputToken);
  };

  return (
    <section className="rounded-2xl border border-slate-800 bg-slate-900/70 p-6 shadow-xl">
      <header className="mb-4 flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold">Swap</h2>
          <p className="text-sm text-slate-400">Executeur de swaps Syntra via HyperEVM</p>
        </div>
        <button
          type="button"
          className="rounded-full border border-slate-700 bg-slate-800 p-2 hover:border-syntra-primary"
          onClick={flipTokens}
          aria-label="Intervertir"
        >
          <ArrowDownUp className="h-4 w-4" />
        </button>
      </header>
      <div className="space-y-4">
        <TokenField label="From" token={inputToken} onTokenChange={setInputToken} amount={amount} onAmountChange={setAmount} />
        <TokenField label="To" token={outputToken} onTokenChange={setOutputToken} amount={amount} readOnly />
        <button className="w-full rounded-lg bg-syntra-primary py-3 font-medium text-white transition hover:brightness-110">
          Connect wallet
        </button>
      </div>
    </section>
  );
}

interface TokenFieldProps {
  label: string;
  token: string;
  onTokenChange: (token: string) => void;
  amount: string;
  onAmountChange?: (value: string) => void;
  readOnly?: boolean;
}

function TokenField({ label, token, onTokenChange, amount, onAmountChange, readOnly }: TokenFieldProps) {
  return (
    <label className="block">
      <span className="mb-2 block text-xs uppercase tracking-wider text-slate-400">{label}</span>
      <div className="flex items-center gap-3 rounded-xl border border-slate-800 bg-slate-950 px-4 py-3">
        <select
          className="rounded border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
          value={token}
          onChange={(event) => onTokenChange(event.target.value)}
        >
          {TOKENS.map((item) => (
            <option key={item.symbol} value={item.symbol}>
              {item.symbol}
            </option>
          ))}
        </select>
        <input
          className="flex-1 bg-transparent text-right text-lg font-semibold outline-none"
          placeholder="0.0"
          value={amount}
          onChange={(event) => onAmountChange?.(event.target.value)}
          readOnly={readOnly}
        />
      </div>
    </label>
  );
}
