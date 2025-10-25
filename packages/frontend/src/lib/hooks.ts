import { useQuery } from '@tanstack/react-query';
import axios from 'axios';
import { useApiContext } from './apiContext.js';

export function useMetrics() {
  const { apiHost } = useApiContext();
  return useQuery({
    queryKey: ['metrics', apiHost],
    queryFn: async () => {
      const { data } = await axios.get(`${apiHost}/metrics`);
      return data as { tvlUsd: number; volume24hUsd: number; protocolFeesUsd: number };
    },
    staleTime: 30_000
  });
}

export function useLeaderboard(limit = 10) {
  const { apiHost } = useApiContext();
  return useQuery({
    queryKey: ['leaderboard', apiHost, limit],
    queryFn: async () => {
      const { data } = await axios.get(`${apiHost}/leaderboard`, { params: { limit } });
      return data as { entries: Array<{ address: string; points: number }> };
    },
    staleTime: 60_000
  });
}

export function useDistribution() {
  const { apiHost } = useApiContext();
  return useQuery({
    queryKey: ['distribution', apiHost],
    queryFn: async () => {
      const { data } = await axios.get(`${apiHost}/distribution/today`);
      return data as { total: number; lp: number; swappers: number; referrals: number };
    },
    refetchInterval: 60_000
  });
}
