import React, { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { formatDistanceToNow } from 'date-fns';
import { advisoriesApi, authApi } from '../api/client';
import { buttonClass, fieldClass, labelClass, Loaded, PageHeader, Panel } from '../components/common/Panel';

const LANGUAGES = { ta: 'Tamil', te: 'Telugu', hi: 'Hindi', en: 'English' };
type Language = keyof typeof LANGUAGES;
const EMPTY = { title: '', body: '', severity: 'info' };

export const AdvisoryBroadcaster: React.FC = () => {
  const [draft, setDraft] = useState('');
  const [language, setLanguage] = useState<Language>('ta');
  const [message, setMessage] = useState(EMPTY);
  const [district, setDistrict] = useState('');
  const [approved, setApproved] = useState(false);
  // One key per message: pressing again after a lost answer does not send it twice.
  const [key, setKey] = useState(() => crypto.randomUUID());
  const me = useQuery({ queryKey: ['me'], queryFn: authApi.me });
  const recent = useQuery({ queryKey: ['advisories'], queryFn: advisoriesApi.recent });

  /** Approval is for exactly what is on the screen; any change needs a new one. */
  const change = (part: Partial<typeof EMPTY>) => {
    setMessage((m) => ({ ...m, ...part }));
    setApproved(false);
    setKey(crypto.randomUUID());
  };
  const translate = useMutation({
    mutationFn: () => advisoriesApi.translate(draft, language),
    onSuccess: (t) => change({ body: t.translated_text }),
  });
  const isAdmin = me.data?.role === 'admin';
  const target = isAdmin ? district.trim() : me.data?.district ?? '';
  const send = useMutation({
    mutationFn: () => advisoriesApi.broadcast({ ...message, language, target_district: target || null, client_log_id: key }),
    onSuccess: () => {
      change(EMPTY);
      setDraft('');
      void recent.refetch();
    },
  });
  const ready = approved && message.title.trim() && message.body.trim() && me.data && (isAdmin || target);

  return (
    <div className="space-y-4">
      <PageHeader title="Advisories" note="Farmers see the message in the AquaVerse app exactly as it is written here." />
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <Panel title="Draft in English (optional)" note="A machine translation is a starting point. Correct it before sending.">
          <label className={labelClass}>
            <span>English text</span>
            <textarea rows={6} value={draft} onChange={(e) => setDraft(e.target.value)} maxLength={5000} className={fieldClass} />
          </label>
          <button disabled={!draft.trim() || language === 'en' || translate.isPending} onClick={() => translate.mutate()} className={buttonClass}>
            {translate.isPending ? 'Translating…' : `Translate to ${LANGUAGES[language]}`}
          </button>
          {translate.error && (
            <p role="alert" className="text-sm text-risk-critical">
              No translation: {translate.error.message.replace(/\.$/, '')}. Write the message yourself.
            </p>
          )}
        </Panel>

        <Panel title="Message to farmers">
          <div className="grid grid-cols-2 gap-3">
            <label className={labelClass}>
              <span>Language</span>
              <select
                value={language}
                onChange={(e) => {
                  setLanguage(e.target.value as Language);
                  change({});
                }}
                className={fieldClass}
              >
                {Object.entries(LANGUAGES).map(([code, name]) => (
                  <option key={code} value={code}>
                    {name}
                  </option>
                ))}
              </select>
            </label>
            <label className={labelClass}>
              <span>Importance</span>
              <select value={message.severity} onChange={(e) => change({ severity: e.target.value })} className={fieldClass}>
                <option value="info">Information</option>
                <option value="warning">Warning</option>
                <option value="critical">Urgent</option>
              </select>
            </label>
          </div>
          {isAdmin ? (
            <label className={labelClass}>
              <span>District (empty: every district)</span>
              <input
                value={district}
                onChange={(e) => {
                  setDistrict(e.target.value);
                  change({});
                }}
                className={fieldClass}
              />
            </label>
          ) : (
            <p className="text-sm">
              District: <strong>{target || (me.data ? 'your account has none' : '…')}</strong>
            </p>
          )}
          <label className={labelClass}>
            <span>Title in {LANGUAGES[language]}</span>
            <input value={message.title} onChange={(e) => change({ title: e.target.value })} maxLength={500} className={fieldClass} />
          </label>
          <label className={labelClass}>
            <span>Message in {LANGUAGES[language]}</span>
            <textarea rows={6} value={message.body} onChange={(e) => change({ body: e.target.value })} maxLength={5000} className={fieldClass} />
          </label>
          <label className="flex items-start gap-2 text-sm">
            <input type="checkbox" checked={approved} onChange={(e) => setApproved(e.target.checked)} className="mt-1" />
            I have read this message in {LANGUAGES[language]} and it is correct.
          </label>
          <button disabled={!ready || send.isPending} onClick={() => send.mutate()} className={buttonClass}>
            {send.isPending ? 'Sending…' : 'Send to farmers'}
          </button>
          <p aria-live="polite" className="text-sm">
            {send.isSuccess && !message.body && 'The advisory was sent.'}
            {send.error && <span className="text-risk-critical">Not sent: {send.error.message}</span>}
          </p>
        </Panel>
      </div>
      <Panel title="Sent advisories">
        <Loaded query={recent} isEmpty={(page) => !page.items.length} empty="No advisory has been sent.">
          {(page) => (
            <ul className="divide-y divide-surface-border dark:divide-surface-darkBorder text-sm">
              {page.items.map((a) => (
                <li key={a.id} className="py-3">
                  <div className="font-bold">{a.title}</div>
                  <p className="whitespace-pre-line">{a.body}</p>
                  <div className="text-xs text-slate-500 mt-1">
                    {a.target_district ?? 'Every district'}, {LANGUAGES[a.language as Language] ?? a.language},{' '}
                    {formatDistanceToNow(new Date(a.issued_at), { addSuffix: true })}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </Loaded>
      </Panel>
    </div>
  );
};
