/** The names the API uses for what is measured in a pond. */
export const PARAMETERS = {
  dissolved_oxygen_mgl: { label: 'Oxygen', unit: 'mg/L' },
  ph: { label: 'pH', unit: '' },
  temperature_c: { label: 'Water temperature', unit: '°C' },
  salinity_ppt: { label: 'Salinity', unit: 'ppt' },
  ammonia_nh3_mgl: { label: 'Ammonia (NH₃)', unit: 'mg/L' },
  turbidity_ntu: { label: 'Turbidity', unit: 'NTU' },
} as const;

export type ParameterKey = keyof typeof PARAMETERS;

/** What the risk model works with, besides the readings themselves. */
const MODEL_INPUTS: Record<string, string> = {
  do_mg_l: 'Oxygen',
  water_temp_c: 'Water temperature',
  tan_mg_l: 'Total ammonia',
  nh3_un_ionised: 'Ammonia (NH₃)',
  no2_mg_l: 'Nitrite',
  no3_mg_l: 'Nitrate',
  alkalinity_mg_l: 'Alkalinity',
  alkalinity_trend_7d: 'Alkalinity trend, 7 days',
  tan_slope_3d: 'Total ammonia trend, 3 days',
  secchi_cm: 'Water clarity',
  night_do_min: 'Lowest oxygen at night',
  night_do_min_3d_trend: 'Lowest oxygen at night, 3-day trend',
  do_amplitude: 'Oxygen difference between day and night',
  stress_hours_lt3_24h: 'Hours below 3 mg/L oxygen, 24 hours',
  stress_hours_lt3_7d: 'Hours below 3 mg/L oxygen, 7 days',
  biomass_est_kg: 'Estimated stock weight',
  feed_kg_7d_cum: 'Feed given in 7 days',
  fcr_running: 'Feed conversion so far',
  doc: 'Days since stocking',
  management_quality: 'Pond management',
  data_health_score: 'Completeness of the readings',
  wind_mean_24h: 'Wind, 24 hours',
  rain_48h_mm: 'Rain, 48 hours',
  solar_rad_24h: 'Sunlight, 24 hours',
};

export const labelOf = (key: string) => {
  const other = key.replaceAll('_', ' ');
  return PARAMETERS[key as ParameterKey]?.label ?? MODEL_INPUTS[key] ?? other[0].toUpperCase() + other.slice(1);
};
export const sourceLabel: Record<string, string> = {
  manual: 'entered by hand',
  sensor: 'sensor',
  import: 'imported',
  simulated: 'simulated',
  recorded: 'measured',
  unavailable: 'not available',
};
