import React from 'react';
import type { Schemas } from '../../api/client';

export type Status = Schemas['PondSummary']['status'];

/** The server's judgement of the pond, in the words the phone app uses. Worst first. */
export const STATUSES: Record<Status, { label: string; colour: string; badge: string }> = {
  critical: {
    label: 'Act now',
    colour: '#dc3545',
    badge: 'bg-risk-criticalBg text-risk-critical border-risk-criticalBorder',
  },
  watch: {
    label: 'Watch',
    colour: '#d9822b',
    badge: 'bg-risk-warningBg text-amber-800 dark:text-amber-300 border-risk-warningBorder',
  },
  unknown: {
    label: 'Not known',
    colour: '#94a3b8',
    badge: 'bg-slate-100 text-slate-700 border-slate-300 dark:bg-slate-800 dark:text-slate-300',
  },
  good: {
    label: 'Good',
    colour: '#2e9c7a',
    badge: 'bg-risk-healthyBg text-mint-700 dark:text-mint-400 border-risk-healthyBorder',
  },
};

export const StatusBadge: React.FC<{ status: Status }> = ({ status }) => (
  <span className={`inline-block whitespace-nowrap px-2 py-0.5 rounded-full font-bold text-xs border ${STATUSES[status].badge}`}>
    {STATUSES[status].label}
  </span>
);
