/** Single authenticated transport for every browser-to-FastAPI request. */
import type { components } from './generated-sdk';
import { labelOf } from '../lib/parameters';
import { endSession, getSession, sessionSignal } from './session';

export type Schemas = components['schemas'];
type Query = Record<string, string | number | undefined>;

export class ApiError extends Error {
  constructor(public readonly status: number, message: string) {
    super(message);
    this.name = 'ApiError';
  }
}

export async function apiRequest<T>(
  path: string,
  { query, body, ...options }: { method?: string; query?: Query; body?: unknown } = {},
): Promise<T> {
  const params = new URLSearchParams();
  for (const [key, value] of Object.entries(query ?? {})) {
    if (value !== undefined && value !== '') params.set(key, String(value));
  }
  const token = getSession()?.token;
  const response = await fetch(params.size ? `${path}?${params}` : path, {
    ...options,
    body: body === undefined ? undefined : JSON.stringify(body),
    headers: {
      ...(token && { Authorization: `Bearer ${token}` }),
      ...(body !== undefined && { 'Content-Type': 'application/json' }),
    },
    signal: sessionSignal(),
  });
  if (!response.ok) {
    const problem = await response.json().catch(() => undefined);
    if (response.status === 401 && token) endSession(token);
    const wrong = problem?.errors
      ?.map((e: { loc: string[]; msg: string }) => `${labelOf(String(e.loc.at(-1)))}: ${e.msg}`)
      .join('. ');
    throw new ApiError(response.status, wrong || problem?.detail || `Request failed (${response.status})`);
  }
  return (response.status === 204 ? undefined : await response.json()) as T;
}

type Page<T> = { items: T[]; next_cursor?: string | null };

const post = <T>(path: string, body: unknown) => apiRequest<T>(path, { method: 'POST', body });

export const authApi = {
  password: (username: string, password: string) =>
    post<Schemas['TokenOut']>('/v1/auth/token', { grant_type: 'password', username, password }),
  requestCode: (phone: string) => post<Schemas['OtpRequestOut']>('/v1/auth/otp/request', { phone }),
  verifyCode: (phone: string, requestId: string, otp: string) =>
    post<Schemas['OtpVerifyOut']>('/v1/auth/otp/verify', { phone, request_id: requestId, otp }),
  me: () => apiRequest<Schemas['UserMeOut']>('/v1/auth/me'),
};

/** Signs out here at once; the server is told even if this page is leaving. */
export function signOut() {
  const token = getSession()?.token;
  if (!token) return;
  void fetch('/v1/auth/session', {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${token}` },
    keepalive: true,
  }).catch(() => undefined);
  endSession(token);
}

export interface PondFeature {
  id: string;
  geometry: { type: 'Point'; coordinates: [number, number] };
  properties: { pond_name: string; district: string };
}

export const pondsApi = {
  summaries: () => apiRequest<Schemas['PondSummary'][]>('/v1/ponds/summary'),
  summary: (id: string) => apiRequest<Schemas['PondSummary']>(`/v1/ponds/${id}/summary`),
  risk: (id: string) => apiRequest<Schemas['RiskOut']>(`/v1/ponds/${id}/risk`),
  readings: (id: string) =>
    apiRequest<Schemas['PondTimeseriesOut']>(`/v1/ponds/${id}/timeseries`, { query: { limit: 200 } }),
  forecast: (id: string) => apiRequest<Schemas['ForecastOut']>(`/v1/ponds/${id}/forecast/do`),
  twin: (id: string) => apiRequest<Schemas['StateVector']>(`/v1/twin/${id}/state`),
  whatIf: (id: string, scenario: Partial<Schemas['WhatIfScenario']>) =>
    post<Schemas['WhatIfOut']>(`/v1/twin/${id}/whatif`, scenario),
  addReading: (reading: Partial<Schemas['LogIn']>) => post<Schemas['LogOut']>('/v1/logs', reading),
  ask: (question: Schemas['AskIn']) => post<Schemas['AskOut']>('/v1/ask', question),
};

export const geoApi = {
  ponds: () => apiRequest<{ features: PondFeature[] }>('/v1/geo/ponds'),
  clusters: () => apiRequest<GeoJSON.FeatureCollection>('/v1/geo/clusters'),
};

export const advisoriesApi = {
  recent: () => apiRequest<Page<Schemas['AdvisoryOut']>>('/v1/advisories', { query: { limit: 10 } }),
  broadcast: (advisory: Schemas['BroadcastIn']) =>
    post<Schemas['AdvisoryOut']>('/v1/advisories/broadcast', advisory),
  translate: (text: string, target_lang: string) =>
    post<Schemas['TranslateOut']>('/v1/translate', { text, target_lang }),
};

export const operationsApi = {
  metrics: () => apiRequest<Schemas['ModelMetricsOut']>('/v1/models/metrics'),
  drift: () => apiRequest<Page<Schemas['DriftReport']>>('/v1/models/drift'),
  dataQuality: () => apiRequest<Schemas['DataQualityOut']>('/v1/data-quality'),
};

export interface ReportJob {
  job_id: string;
  status: 'queued' | 'running' | 'completed' | 'failed';
  download_url: string | null;
  error?: string | null;
}

export const reportsApi = {
  request: (format: 'pdf' | 'xlsx') => apiRequest<ReportJob>('/v1/reports/export', { query: { format } }),
  status: (id: string) => apiRequest<ReportJob>(`/v1/reports/export/${id}`),
};
