import React from 'react';
import { useQuery } from '@tanstack/react-query';
import { formatDistanceToNow } from 'date-fns';
import { operationsApi, pondsApi } from '../api/client';
import { Loaded, Notice, PageHeader, Panel, Stat } from '../components/common/Panel';
import { labelOf } from '../lib/parameters';

export const DataQuality: React.FC = () => {
  const quality = useQuery({ queryKey: ['data-quality'], queryFn: operationsApi.dataQuality });
  const summaries = useQuery({ queryKey: ['summaries'], queryFn: pondsApi.summaries });

  return (
    <div className="space-y-4">
      <PageHeader
        title="Data quality"
        note="How complete and how recent the readings are. Stuck sensors and calibration dates are not recorded yet, so they are not shown."
      />
      <Loaded query={quality}>
        {(q) => (
          <>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <Stat label="Readings in the last 7 days" value={q.total_logs_last_7d.toLocaleString()} />
              <Stat label="Ponds without a recent reading" value={q.sensor_offline_ponds} note={`Nothing measured for ${q.stale_threshold_hours} hours or more`} />
            </div>
            <Panel title="Missing from readings, last 7 days">
              {q.total_logs_last_7d === 0 ? (
                <Notice>There were no readings to check.</Notice>
              ) : (
                <ul className="space-y-2 text-sm">
                  {Object.entries(q.missing_parameter_rates).map(([key, rate]) => (
                    <li key={key} className="grid grid-cols-[10rem_1fr_3rem] items-center gap-3">
                      <span>{labelOf(key)}</span>
                      <span className="h-2 bg-slate-200 dark:bg-slate-700 rounded-full overflow-hidden">
                        <span className="block h-full bg-amber-500" style={{ width: `${rate * 100}%` }} />
                      </span>
                      <span className="text-right">{Math.round(rate * 100)}%</span>
                    </li>
                  ))}
                </ul>
              )}
            </Panel>
          </>
        )}
      </Loaded>
      <Panel title="Ponds without a current oxygen reading" note="No risk score is given for these ponds until somebody measures.">
        <Loaded query={summaries} isEmpty={(ponds) => !ponds.some((p) => p.is_stale)} empty="Every pond has a current oxygen reading.">
          {(ponds) => (
            <ul className="divide-y divide-surface-border dark:divide-surface-darkBorder text-sm">
              {ponds
                .filter((p) => p.is_stale)
                .map((p) => (
                  <li key={p.pond.id} className="py-2 flex flex-wrap justify-between gap-2">
                    <span>
                      <strong>{p.pond.name}</strong>, {p.pond.district}
                      <span className="block text-xs text-slate-500">{p.stale_reason}</span>
                    </span>
                    <span>
                      {p.last_reading_at
                        ? `Last reading ${formatDistanceToNow(new Date(p.last_reading_at), { addSuffix: true })}`
                        : 'Never measured'}
                    </span>
                  </li>
                ))}
            </ul>
          )}
        </Loaded>
      </Panel>
    </div>
  );
};
