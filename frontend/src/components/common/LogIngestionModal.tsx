import React, { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { pondsApi } from '../../api/client';
import { ParameterKey, PARAMETERS } from '../../lib/parameters';
import { Modal } from './Modal';
import { buttonClass, fieldClass, labelClass } from './Panel';

const FIELDS = Object.keys(PARAMETERS) as ParameterKey[];

export const LogIngestionModal: React.FC<{ pondId: string; onClose: () => void }> = ({ pondId, onClose }) => {
  const queries = useQueryClient();
  const [values, setValues] = useState<Partial<Record<ParameterKey, string>>>({});
  const [notes, setNotes] = useState('');
  // Fixed when the form opens, so a repeated attempt is the same reading.
  const [identity] = useState(() => ({ client_log_id: crypto.randomUUID(), recorded_at: new Date().toISOString() }));
  const measured = FIELDS.filter((key) => values[key]);
  const save = useMutation({
    mutationFn: () =>
      pondsApi.addReading({
        ...identity,
        pond_id: pondId,
        ...Object.fromEntries(measured.map((key) => [key, Number(values[key])])),
        notes: notes.trim() || null,
      }),
    onSuccess: () => {
      void queries.invalidateQueries();
      onClose();
    },
  });

  return (
    <Modal title="Add a reading" onClose={onClose}>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          save.mutate();
        }}
        className="space-y-4"
      >
        <p className="text-sm text-slate-600 dark:text-slate-400">Fill in only what was measured just now. Leave the rest empty.</p>
        <div className="grid grid-cols-2 gap-3">
          {FIELDS.map((key) => (
            <label key={key} className={labelClass}>
              <span>
                {PARAMETERS[key].label} {PARAMETERS[key].unit && `(${PARAMETERS[key].unit})`}
              </span>
              <input
                type="number"
                step="any"
                min="0"
                value={values[key] ?? ''}
                onChange={(e) => setValues((v) => ({ ...v, [key]: e.target.value }))}
                className={fieldClass}
              />
            </label>
          ))}
        </div>
        <label className={labelClass}>
          <span>Note</span>
          <input value={notes} onChange={(e) => setNotes(e.target.value)} maxLength={1000} className={fieldClass} />
        </label>
        {save.error && (
          <p role="alert" className="text-sm text-risk-critical">
            Not saved: {save.error.message}
          </p>
        )}
        <button type="submit" disabled={save.isPending || (!measured.length && !notes.trim())} className={buttonClass}>
          {save.isPending ? 'Saving…' : 'Save reading'}
        </button>
      </form>
    </Modal>
  );
};
