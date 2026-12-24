import React from 'react';
import { useQuery } from '@tanstack/react-query';
import { operationsApi } from '../api/client';
import { Loaded, PageHeader, Panel, Stat } from '../components/common/Panel';
import { labelOf } from '../lib/parameters';

export const ModelOperations: React.FC = () => {
  const metrics = useQuery({ queryKey: ['model-metrics'], queryFn: operationsApi.metrics });
  const drift = useQuery({ queryKey: ['model-drift'], queryFn: operationsApi.drift });

  return (
    <div className="space-y-4">
      <PageHeader
        title="Models"
        note="Alert precision, recall and calibration need confirmed outcomes from the field. None have been collected, so there is nothing to report yet."
      />
      <Loaded query={metrics}>
        {(m) => (
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <Stat label="Answers rejected for unsupported numbers" value={m.rejected_attempts} note="Should be 0. Since the server started." />
            <Stat label="Requests served" value={m.total_requests.toLocaleString()} note="Since the server started" />
            <Stat label="Slowest 5% of requests" value={`${Math.round(m.p95_latency_ms)} ms`} note="Or slower" />
          </div>
        )}
      </Loaded>
      <Loaded query={drift} isEmpty={(d) => !d.items.length} empty="No drift report yet.">
        {({ items: [report] }) => (
          <Panel
            title="Difference between this week's readings and earlier ones"
            note={`Population stability index for ${report.model_name} ${report.model_version}. Above ${report.alert_threshold} the model should be checked.`}
          >
            {Object.keys(report.feature_drift).length === 0 ? (
              <p className="text-sm text-slate-500">There are too few readings to compare.</p>
            ) : (
              <table className="w-full text-sm text-left">
                <tbody>
                  {Object.entries(report.feature_drift).map(([key, psi]) => (
                    <tr key={key} className="border-b border-surface-border dark:border-surface-darkBorder">
                      <th className="py-2 font-normal">{labelOf(key)}</th>
                      <td className={`py-2 text-right font-bold ${psi > report.alert_threshold ? 'text-risk-critical' : ''}`}>
                        {psi.toFixed(3)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </Panel>
        )}
      </Loaded>
    </div>
  );
};
