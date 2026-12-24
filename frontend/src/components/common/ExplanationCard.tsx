import React from 'react';
import type { Schemas } from '../../api/client';
import { labelOf } from '../../lib/parameters';
import { Panel } from './Panel';

/** The risk score and what moved it, as the model reported them. */
export const ExplanationCard: React.FC<{ risk: Schemas['RiskOut'] }> = ({ risk }) => {
  const drivers = [...risk.shap_contributions]
    .filter((d) => d.shap_value !== 0)
    .sort((a, b) => Math.abs(b.shap_value) - Math.abs(a.shap_value))
    .slice(0, 6);
  const largest = Math.max(...drivers.map((d) => Math.abs(d.shap_value)), 0);

  return (
    <Panel
      title="24-hour risk score"
      note={`A model's estimate from 0 to 1. It has not been checked against field outcomes and does not replace the readings. ${risk.model_version}`}
    >
      <p className="text-3xl font-bold">{risk.suppressed ? 'No score' : risk.risk_score.toFixed(2)}</p>
      {risk.suppression_reason && <p className="text-sm">{risk.suppression_reason}</p>}
      {!risk.suppressed && !!drivers.length && (
        <>
          <h3 className="text-sm font-semibold pt-2">What moved the score</h3>
          <ul className="space-y-2 text-sm">
            {drivers.map((d) => (
              <li key={d.feature}>
                <div className="flex justify-between gap-2">
                  <span>{labelOf(d.feature)}</span>
                  <span>{d.shap_value > 0 ? 'raises risk' : 'lowers risk'}</span>
                </div>
                <div className="h-2 rounded-full bg-slate-200 dark:bg-slate-700 overflow-hidden">
                  <div
                    className={`h-full ${d.shap_value > 0 ? 'bg-risk-critical' : 'bg-mint-600'}`}
                    style={{ width: `${(Math.abs(d.shap_value) / largest) * 100}%` }}
                  />
                </div>
              </li>
            ))}
          </ul>
        </>
      )}
      {!!risk.missing_inputs?.length && (
        <p className="text-sm text-slate-600 dark:text-slate-400">
          Not measured in the last 24 hours: {risk.missing_inputs.map(labelOf).join(', ')}.
        </p>
      )}
    </Panel>
  );
};
