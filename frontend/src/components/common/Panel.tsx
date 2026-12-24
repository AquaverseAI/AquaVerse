import React from 'react';
import type { UseQueryResult } from '@tanstack/react-query';

export const PageHeader: React.FC<{ title: string; note?: string; children?: React.ReactNode }> = ({
  title,
  note,
  children,
}) => (
  <div className="instrument-card p-4 rounded-xl flex flex-col md:flex-row md:items-center justify-between gap-4">
    <div>
      <h1 className="text-lg font-bold text-ocean-900 dark:text-slate-100">{title}</h1>
      {note && <p className="text-sm text-slate-600 dark:text-slate-400 mt-1">{note}</p>}
    </div>
    {children && <div className="flex flex-wrap items-center gap-2 shrink-0">{children}</div>}
  </div>
);

export const Panel: React.FC<{ title: string; note?: string; className?: string; children: React.ReactNode }> = ({
  title,
  note,
  className = '',
  children,
}) => (
  <section className={`instrument-card p-5 rounded-xl space-y-3 ${className}`}>
    <div className="border-b border-surface-border dark:border-surface-darkBorder pb-2">
      <h2 className="text-sm font-bold text-ocean-900 dark:text-slate-100">{title}</h2>
      {note && <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">{note}</p>}
    </div>
    {children}
  </section>
);

export const Notice: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <p className="py-6 text-center text-sm text-slate-500 dark:text-slate-400">{children}</p>
);

/** Shows data only when there is some. A failure or a gap is said, never filled in. */
export function Loaded<T>({
  query,
  empty,
  isEmpty = () => false,
  children,
}: {
  query: Pick<UseQueryResult<T>, 'data' | 'error'>;
  empty?: React.ReactNode;
  isEmpty?: (data: T) => boolean;
  children: (data: T) => React.ReactNode;
}) {
  if (query.data === undefined) {
    if (!query.error) return <Notice>Loading…</Notice>;
    return (
      <p role="alert" className="py-6 text-center text-sm text-risk-critical">
        Could not load this: {query.error.message}
      </p>
    );
  }
  return <>{isEmpty(query.data) ? <Notice>{empty}</Notice> : children(query.data)}</>;
}

export const Stat: React.FC<{ label: string; value: React.ReactNode; note?: string }> = ({ label, value, note }) => (
  <div className="instrument-card p-4 rounded-xl space-y-1">
    <div className="text-xs text-slate-500 dark:text-slate-400 font-semibold">{label}</div>
    <div className="text-3xl font-bold text-ocean-900 dark:text-slate-100">{value}</div>
    {note && <div className="text-xs text-slate-500 dark:text-slate-400">{note}</div>}
  </div>
);

export const buttonClass =
  'px-4 py-2 text-sm font-semibold rounded-lg bg-teal-700 hover:bg-teal-800 text-white disabled:opacity-50 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-teal-600';
export const fieldClass =
  'w-full text-sm p-2 rounded-lg bg-surface-cardSubtle dark:bg-surface-darkCardAlt border border-surface-border dark:border-surface-darkBorder text-ocean-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600';
export const labelClass = 'block space-y-1 text-sm text-slate-700 dark:text-slate-300';
