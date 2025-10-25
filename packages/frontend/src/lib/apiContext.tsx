import { createContext, useContext } from 'react';

interface ApiContextValue {
  apiHost: string;
  setApiHost: (value: string) => void;
}

const ApiContext = createContext<ApiContextValue | undefined>(undefined);

export function ApiProvider({ value, children }: { value: ApiContextValue; children: React.ReactNode }) {
  return <ApiContext.Provider value={value}>{children}</ApiContext.Provider>;
}

export function useApiContext() {
  const ctx = useContext(ApiContext);
  if (!ctx) {
    throw new Error('useApiContext must be used inside ApiProvider');
  }
  return ctx;
}
