import React, { lazy, Suspense, useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import ReactECharts from 'echarts-for-react';
import { formatDistanceToNow } from 'date-fns';
import { pondsApi, Schemas } from '../api/client';
import { AskFarmerModal } from '../components/common/AskFarmerModal';
import { ExplanationCard } from '../components/common/ExplanationCard';
import { LogIngestionModal } from '../components/common/LogIngestionModal';
import { buttonClass, fieldClass, labelClass, Loaded, Notice, PageHeader, Panel } from '../components/common/Panel';
import { StatusBadge } from '../components/common/StatusBadge';
import { ParameterKey, PARAMETERS, sourceLabel } from '../lib/parameters';

// three.js is most of the page's weight and only this view needs it.
const PondDigitalTwin3D = lazy(() =>
  import('../components/common/PondDigitalTwin3D').then((m) => ({ default: m.PondDigitalTwin3D })),
);

const AXIS = { axisLabel: { color: '#64748b' }, splitLine: { lineStyle: { color: 'rgba(100,116,139,.2)' } } };
const GRID = { left: 8, right: 16, top: 24, bottom: 8, containLabel: true };

const Readings: React.FC<{ points: Schemas['PondTimeseriesPoint'][] }> = ({ points }) => {
  const [key, setKey] = useState<ParameterKey>('dissolved_oxygen_mgl');
  const measured = points.filter((p) => p[key] != null);
  const at = (source: 'real' | 'simulated') =>
    measured
      .filter((p) => (p.source === 'simulated') === (source === 'simulated'))
      .map((p) => [p.recorded_at, p[key]]);
  return (
    <>
      <select aria-label="Measurement" value={key} onChange={(e) => setKey(e.target.value as ParameterKey)} className={`${fieldClass} max-w-xs`}>
        {Object.entries(PARAMETERS).map(([k, p]) => (
          <option key={k} value={k}>
            {p.label}
          </option>
        ))}
      </select>
      {measured.length === 0 ? (
        <Notice>{PARAMETERS[key].label} has not been measured in this pond.</Notice>
      ) : (
        <ReactECharts
          notMerge
          style={{ height: 280 }}
          option={{
            tooltip: { trigger: 'axis' },
            legend: { top: 0, right: 0, textStyle: { color: '#64748b' } },
            grid: { ...GRID, top: 40 },
            xAxis: { type: 'time', ...AXIS },
            yAxis: { type: 'value', name: PARAMETERS[key].unit, scale: true, ...AXIS },
            series: [
              { name: 'Measured', type: 'line', data: at('real'), itemStyle: { color: '#1f8aa6' } },
              { name: 'Simulated', type: 'line', data: at('simulated'), itemStyle: { color: '#d97706' }, lineStyle: { type: 'dashed' } },
            ].filter((s) => s.data.length),
          }}
        />
      )}
    </>
  );
};

const Forecast: React.FC<{ forecast: Schemas['ForecastOut'] }> = ({ forecast }) => (
  <>
    <ReactECharts
      style={{ height: 240 }}
      option={{
        tooltip: { trigger: 'axis' },
        legend: { top: 0, right: 0, textStyle: { color: '#64748b' } },
        grid: { ...GRID, top: 40 },
        xAxis: { type: 'time', ...AXIS },
        yAxis: { type: 'value', name: 'mg/L', min: 0, ...AXIS },
        series: (['p90', 'p50', 'p10'] as const).map((band) => ({
          name: { p90: 'High (9 in 10 below)', p50: 'Middle', p10: 'Low (1 in 10 below)' }[band],
          type: 'line',
          showSymbol: false,
          data: forecast.points.map((p) => [p.forecasted_at, p[band]]),
          itemStyle: { color: '#1f8aa6' },
          lineStyle: { type: band === 'p50' ? 'solid' : 'dashed', opacity: band === 'p50' ? 1 : 0.6 },
        })),
      }}
    />
    <p className="text-xs text-slate-500">
      The range of this pond’s own readings at the same hours on earlier days. It does not know about today’s weather or feeding.
    </p>
  </>
);

const TwinValues: React.FC<{ state: Schemas['StateVector'] }> = ({ state }) => (
  <dl className="grid grid-cols-2 gap-3 text-sm">
    {(Object.keys(PARAMETERS) as ParameterKey[]).map((key) => {
      const source = state.sources[key] ?? 'unavailable';
      const at = state.recorded_at?.[key];
      return (
        <div key={key} className={`p-3 rounded-lg border ${source === 'simulated' ? 'border-dashed border-amber-500' : 'border-surface-border dark:border-surface-darkBorder'}`}>
          <dt className="text-xs text-slate-500">{PARAMETERS[key].label}</dt>
          <dd className="font-bold">{state[key] == null ? 'Not available' : `${state[key]} ${PARAMETERS[key].unit}`}</dd>
          {source !== 'unavailable' && (
            <dd className="text-xs text-slate-500">
              {sourceLabel[source]}
              {at && ` ${formatDistanceToNow(new Date(at), { addSuffix: true })}`}
            </dd>
          )}
        </div>
      );
    })}
  </dl>
);

const WhatIf: React.FC<{ pondId: string }> = ({ pondId }) => {
  const [oxygen, setOxygen] = useState(0);
  const [temperature, setTemperature] = useState(0);
  const run = useMutation({
    mutationFn: () => pondsApi.whatIf(pondId, { delta_dissolved_oxygen_mgl: oxygen, delta_temperature_c: temperature }),
  });
  const slider = (label: string, value: number, set: (n: number) => void, unit: string) => (
    <label className={labelClass}>
      <span>
        {label}: <strong>{`${value > 0 ? '+' : ''}${value} ${unit}`}</strong>
      </span>
      <input
        type="range"
        min={-5}
        max={5}
        step={0.5}
        value={value}
        onChange={(e) => {
          set(Number(e.target.value));
          run.reset();
        }}
        className="w-full accent-teal-600"
      />
    </label>
  );
  const change = run.data?.risk_delta ?? 0;
  return (
    <Panel title="What if" note="How the model's score would react to other water conditions. A calculation, not a prediction and not advice.">
      {slider('Oxygen', oxygen, setOxygen, 'mg/L')}
      {slider('Water temperature', temperature, setTemperature, '°C')}
      <button onClick={() => run.mutate()} disabled={run.isPending || (!oxygen && !temperature)} className={buttonClass}>
        Calculate
      </button>
      <p aria-live="polite" className="text-sm">
        {run.error && <span className="text-risk-critical">{run.error.message}</span>}
        {run.data &&
          (Math.abs(change) < 0.005
            ? 'The risk score would stay the same.'
            : `The risk score would ${change > 0 ? 'rise' : 'fall'} by ${Math.abs(change).toFixed(2)}.`)}
      </p>
    </Panel>
  );
};

export const PondDeepDive: React.FC<{ pondId: string }> = ({ pondId }) => {
  const [open, setOpen] = useState<'reading' | 'ask' | null>(null);
  const [show3d, setShow3d] = useState(false);
  const summary = useQuery({ queryKey: ['summary', pondId], queryFn: () => pondsApi.summary(pondId) });
  const risk = useQuery({ queryKey: ['risk', pondId], queryFn: () => pondsApi.risk(pondId) });
  const readings = useQuery({ queryKey: ['readings', pondId], queryFn: () => pondsApi.readings(pondId) });
  const forecast = useQuery({ queryKey: ['forecast', pondId], queryFn: () => pondsApi.forecast(pondId) });
  const twin = useQuery({ queryKey: ['twin', pondId], queryFn: () => pondsApi.twin(pondId) });

  if (!summary.data) return <Loaded query={summary}>{() => null}</Loaded>;
  const { pond, owner_name, status } = summary.data;
  const simulated = Object.values(twin.data?.sources ?? {}).includes('simulated');

  return (
    <div className="space-y-4">
      <PageHeader title={pond.name} note={[owner_name, pond.village, pond.district, pond.species].filter(Boolean).join(', ')}>
        <StatusBadge status={status} />
        <button onClick={() => setOpen('reading')} className={buttonClass}>
          Add a reading
        </button>
        <button onClick={() => setOpen('ask')} className={buttonClass}>
          Ask about this pond
        </button>
      </PageHeader>
      {open === 'reading' && <LogIngestionModal pondId={pondId} onClose={() => setOpen(null)} />}
      {open === 'ask' && <AskFarmerModal pondId={pondId} onClose={() => setOpen(null)} />}
      {simulated && (
        <p role="note" className="p-3 rounded-lg border border-dashed border-amber-500 text-sm">
          Demo environment: values marked “simulated” were made by a model. Nobody measured them.
        </p>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 items-start">
        <div className="lg:col-span-2 space-y-4">
          <Panel title="Readings" note="The latest 200">
            <Loaded query={readings}>{(r) => <Readings points={[...r.points].reverse()} />}</Loaded>
          </Panel>
          <Panel title="Oxygen in the next hours" note="Calculated from this pond's own past readings">
            <Loaded query={forecast} isEmpty={(f) => !f.points.length} empty={forecast.data?.unavailable_reason}>
              {(f) => <Forecast forecast={f} />}
            </Loaded>
          </Panel>
          <Panel title="3D pond" note="A picture of a typical pond, not of this one. Only the oxygen value is from the records.">
            {show3d ? (
              <Suspense fallback={<Notice>Loading…</Notice>}>
                <PondDigitalTwin3D state={twin.data} />
              </Suspense>
            ) : (
              <button onClick={() => setShow3d(true)} className={buttonClass}>
                Show
              </button>
            )}
          </Panel>
        </div>
        <div className="space-y-4">
          <Loaded query={risk}>{(r) => <ExplanationCard risk={r} />}</Loaded>
          <Panel title="Water now">
            <Loaded query={twin}>{(state) => <TwinValues state={state} />}</Loaded>
          </Panel>
          <WhatIf pondId={pondId} />
        </div>
      </div>
    </div>
  );
};
