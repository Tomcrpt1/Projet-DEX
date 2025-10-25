import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, screen } from '@testing-library/react';
import { http, HttpResponse } from 'msw';
import { setupServer } from 'msw/node';
import { beforeAll, afterAll, afterEach, describe, expect, it } from 'vitest';
import { ApiProvider } from '../../lib/apiContext.js';
import { PointsPanel } from '../PointsPanel.js';

const server = setupServer(
  http.get('http://localhost:3001/api/metrics', () =>
    HttpResponse.json({ tvlUsd: 123, volume24hUsd: 45, protocolFeesUsd: 6 })
  ),
  http.get('http://localhost:3001/api/distribution/today', () =>
    HttpResponse.json({ total: 10_000_000, lp: 7_000_000, swappers: 2_500_000, referrals: 500_000 })
  ),
  http.get('http://localhost:3001/api/leaderboard', () =>
    HttpResponse.json({ entries: [{ address: '0xabc', points: 12345 }] })
  )
);

beforeAll(() => server.listen());
afterEach(() => server.resetHandlers());
afterAll(() => server.close());

describe('PointsPanel', () => {
  it('renders metrics from API', async () => {
    const queryClient = new QueryClient();
    render(
      <QueryClientProvider client={queryClient}>
        <ApiProvider value={{ apiHost: 'http://localhost:3001/api', setApiHost: () => {} }}>
          <PointsPanel />
        </ApiProvider>
      </QueryClientProvider>
    );

    expect(await screen.findByText(/123/)).toBeInTheDocument();
    expect(await screen.findByText(/#1/)).toBeInTheDocument();
  });
});
