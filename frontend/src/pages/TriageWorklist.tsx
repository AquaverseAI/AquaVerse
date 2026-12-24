import React, { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { formatDistanceToNow } from 'date-fns';
import { pondsApi } from '../api/client';
import { fieldClass, Loaded, PageHeader } from '../components/common/Panel';
import { StatusBadge, STATUSES } from '../components/common/StatusBadge';

export const TriageWorklist: React.FC = () => {
  const [status, setStatus] = useState('');
  const query = useQuery({ queryKey: ['summaries'], queryFn: pondsApi.summaries });

  return (
    <div className="space-y-4">
      <PageHeader title="Worklist" note="The most urgent ponds first. “Not known” means nobody has measured lately. It does not mean the pond is fine.">
        <select aria-label="Condition" value={status} onChange={(e) => setStatus(e.target.value)} className={fieldClass}>
          <option value="">All ponds</option>
          {Object.entries(STATUSES).map(([key, { label }]) => (
            <option key={key} value={key}>
              {label}
            </option>
          ))}
        </select>
      </PageHeader>
      <div className="instrument-card rounded-xl overflow-x-auto">
        <Loaded query={query} isEmpty={(p) => !p.length} empty="No ponds are visible to your account.">
          {(ponds) => (
            <table className="w-full text-left text-sm">
              <thead className="text-xs text-slate-500 dark:text-slate-400 border-b border-surface-border dark:border-surface-darkBorder">
                <tr>
                  {['Pond', 'Farmer', 'Condition', 'Oxygen', '24-hour risk score', 'Open alerts', 'Last reading'].map((h) => (
                    <th key={h} className="p-3">
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-surface-border dark:divide-surface-darkBorder">
                {ponds
                  .filter((p) => !status || p.status === status)
                  .map((p) => {
                    const oxygen = p.latest.dissolved_oxygen_mgl;
                    return (
                      <tr key={p.pond.id}>
                        <td className="p-3">
                          <Link to="/ponds/$pondId" params={{ pondId: p.pond.id }} className="font-bold text-teal-800 dark:text-teal-300 underline">
                            {p.pond.name}
                          </Link>
                          <div className="text-xs text-slate-500">{[p.pond.village, p.pond.district].filter(Boolean).join(', ')}</div>
                        </td>
                        <td className="p-3">{p.owner_name ?? 'Not recorded'}</td>
                        <td className="p-3">
                          <StatusBadge status={p.status} />
                        </td>
                        <td className="p-3">
                          {oxygen ? `${oxygen.value} mg/L` : 'Not measured'}
                          {oxygen && (
                            <div className="text-xs text-slate-500">
                              {oxygen.source === 'simulated' && 'simulated, '}
                              {formatDistanceToNow(new Date(oxygen.recorded_at), { addSuffix: true })}
                            </div>
                          )}
                        </td>
                        <td className="p-3">{p.risk.score == null ? 'No score' : p.risk.score.toFixed(2)}</td>
                        <td className="p-3">{p.open_alerts}</td>
                        <td className="p-3">
                          {p.last_reading_at ? formatDistanceToNow(new Date(p.last_reading_at), { addSuffix: true }) : 'Never'}
                        </td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          )}
        </Loaded>
      </div>
    </div>
  );
};
