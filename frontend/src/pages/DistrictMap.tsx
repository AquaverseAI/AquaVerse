import React, { useMemo, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { useNavigate } from '@tanstack/react-router';
import Map, { Layer, MapLayerMouseEvent, Popup, Source } from 'react-map-gl/maplibre';
import 'maplibre-gl/dist/maplibre-gl.css';
import { geoApi, PondFeature, pondsApi } from '../api/client';
import { fieldClass, labelClass } from '../components/common/Panel';
import { Status, StatusBadge, STATUSES } from '../components/common/StatusBadge';

const STYLE = 'https://basemaps.cartocdn.com/gl/positron-gl-style/style.json';
const TAMIL_NADU = { longitude: 78.7, latitude: 10.9, zoom: 6.3 };

type Bounds = [[number, number], [number, number]];

function boundsOf(ponds: PondFeature[]): Bounds | null {
  if (!ponds.length) return null;
  const x = ponds.map((p) => p.geometry.coordinates[0]);
  const y = ponds.map((p) => p.geometry.coordinates[1]);
  return [
    [Math.min(...x), Math.min(...y)],
    [Math.max(...x), Math.max(...y)],
  ];
}

export const DistrictMap: React.FC = () => {
  const navigate = useNavigate();
  const [district, setDistrict] = useState('');
  const [status, setStatus] = useState('');
  const [hovered, setHovered] = useState<PondFeature | null>(null);
  const [mapError, setMapError] = useState(false);
  const ponds = useQuery({ queryKey: ['geo-ponds'], queryFn: geoApi.ponds });
  const summaries = useQuery({ queryKey: ['summaries'], queryFn: pondsApi.summaries });
  const clusters = useQuery({ queryKey: ['geo-clusters'], queryFn: geoApi.clusters });

  const statusById = useMemo(() => Object.fromEntries((summaries.data ?? []).map((s) => [s.pond.id, s.status])), [summaries.data]);
  const statusOf = (pond: PondFeature): Status => statusById[pond.id] ?? 'unknown';
  const all = ponds.data?.features ?? [];
  const districts = useMemo(() => [...new Set(all.map((p) => p.properties.district))].sort(), [all]);
  const shown = all.filter(
    (p) => (!district || p.properties.district === district) && (!status || statusOf(p) === status),
  );
  const collection = {
    type: 'FeatureCollection' as const,
    features: shown.map((p) => ({
      type: 'Feature' as const,
      geometry: p.geometry,
      properties: { id: p.id, colour: STATUSES[statusOf(p)].colour },
    })),
  };
  const find = (event: MapLayerMouseEvent) => shown.find((p) => p.id === event.features?.[0]?.properties.id) ?? null;
  const error = ponds.error ?? summaries.error ?? clusters.error;
  const bounds = boundsOf(all);

  return (
    <div className="relative w-full h-[calc(100vh-100px)] rounded-xl overflow-hidden border border-surface-border dark:border-surface-darkBorder">
      {/* Remounted once the ponds are known, to open on them. */}
      <Map
        key={bounds ? 'ponds' : 'empty'}
        initialViewState={bounds ? { bounds, fitBoundsOptions: { padding: 80, maxZoom: 13 } } : TAMIL_NADU}
        mapStyle={STYLE}
        interactiveLayerIds={['ponds']}
        cursor={hovered ? 'pointer' : 'grab'}
        onMouseMove={(e) => setHovered(find(e))}
        onClick={(e) => {
          const pond = find(e);
          if (pond) navigate({ to: '/ponds/$pondId', params: { pondId: pond.id } });
        }}
        onError={() => setMapError(true)}
      >
        {clusters.data && (
          <Source id="clusters" type="geojson" data={clusters.data}>
            <Layer id="cluster-area" type="fill" paint={{ 'fill-color': STATUSES.critical.colour, 'fill-opacity': 0.12 }} />
            <Layer id="cluster-edge" type="line" paint={{ 'line-color': STATUSES.critical.colour, 'line-width': 2 }} />
          </Source>
        )}
        <Source id="ponds" type="geojson" data={collection}>
          <Layer
            id="ponds"
            type="circle"
            paint={{
              'circle-radius': 8,
              'circle-stroke-width': 2,
              'circle-stroke-color': '#ffffff',
              'circle-color': ['get', 'colour'],
            }}
          />
        </Source>
        {hovered && (
          <Popup
            longitude={hovered.geometry.coordinates[0]}
            latitude={hovered.geometry.coordinates[1]}
            closeButton={false}
            offset={14}
          >
            <div className="space-y-1 text-sm text-slate-800">
              <div className="font-bold">{hovered.properties.pond_name}</div>
              <div>{hovered.properties.district}</div>
              <StatusBadge status={statusOf(hovered)} />
            </div>
          </Popup>
        )}
      </Map>

      <div className="absolute top-4 left-4 w-64 bg-white/95 dark:bg-[#0A0E13]/95 p-4 rounded-xl border border-surface-border dark:border-surface-darkBorder shadow-lg space-y-3">
        <h1 className="font-bold">Ponds on the map</h1>
        {error && <p role="alert" className="text-sm text-risk-critical">Could not load the ponds: {error.message}</p>}
        {ponds.data && !all.length && <p className="text-sm">No pond has a saved location yet.</p>}
        {mapError && <p className="text-sm text-risk-critical">Part of the background map could not be loaded.</p>}
        <label className={labelClass}>
          <span>District</span>
          <select value={district} onChange={(e) => setDistrict(e.target.value)} className={fieldClass}>
            <option value="">All</option>
            {districts.map((d) => (
              <option key={d}>{d}</option>
            ))}
          </select>
        </label>
        <label className={labelClass}>
          <span>Condition</span>
          <select value={status} onChange={(e) => setStatus(e.target.value)} className={fieldClass}>
            <option value="">All</option>
            {Object.entries(STATUSES).map(([key, { label }]) => (
              <option key={key} value={key}>
                {label}
              </option>
            ))}
          </select>
        </label>
        <ul className="space-y-1 text-xs">
          {Object.entries(STATUSES).map(([key, { label, colour }]) => (
            <li key={key} className="flex items-center gap-2">
              <span className="w-3 h-3 rounded-full" style={{ background: colour }} />
              {label}
            </li>
          ))}
          {!!clusters.data?.features.length && <li>Red area: ponds close together with recent alerts</li>}
        </ul>
      </div>
    </div>
  );
};
