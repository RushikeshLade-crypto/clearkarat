import { createContext, useContext } from 'react';
import type { Me } from './types';

export interface AppCtx {
  me: Me;
  logout: () => void;
  /** Increments whenever ledger data changes, so pages reload. */
  version: number;
  changed: () => void;
  openTx: (id: number) => void;
  newEntry: (preset?: { type?: 'issue' | 'return'; partnerId?: number; jobId?: number }) => void;
}

export const AppContext = createContext<AppCtx | null>(null);

export function useApp(): AppCtx {
  const ctx = useContext(AppContext);
  if (!ctx) throw new Error('useApp outside provider');
  return ctx;
}
