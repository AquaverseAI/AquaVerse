import React, { useState } from 'react';
import { useMutation } from '@tanstack/react-query';
import { pondsApi, Schemas } from '../../api/client';
import { labelOf, sourceLabel } from '../../lib/parameters';
import { Modal } from './Modal';
import { buttonClass, fieldClass, labelClass } from './Panel';

export const AskFarmerModal: React.FC<{ pondId: string; onClose: () => void }> = ({ pondId, onClose }) => {
  const [question, setQuestion] = useState('');
  const [language, setLanguage] = useState<Schemas['AskIn']['language']>('en');
  const ask = useMutation({ mutationFn: () => pondsApi.ask({ pond_id: pondId, question, language }) });

  return (
    <Modal title="Ask about this pond" onClose={onClose}>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          ask.mutate();
        }}
        className="space-y-3"
      >
        <label className={labelClass}>
          <span>Question</span>
          <textarea rows={3} value={question} onChange={(e) => setQuestion(e.target.value)} maxLength={1000} className={fieldClass} />
        </label>
        <label className={labelClass}>
          <span>Answer in</span>
          <select value={language} onChange={(e) => setLanguage(e.target.value as typeof language)} className={fieldClass}>
            <option value="en">English</option>
            <option value="ta">Tamil</option>
            <option value="te">Telugu</option>
            <option value="hi">Hindi</option>
          </select>
        </label>
        <button type="submit" disabled={ask.isPending || !question.trim()} className={buttonClass}>
          {ask.isPending ? 'Looking up the records…' : 'Ask'}
        </button>
      </form>
      <div aria-live="polite" className="mt-4 text-sm space-y-3">
        {ask.error && <p className="text-risk-critical">No answer: {ask.error.message}</p>}
        {ask.data && (
          <>
            <p className="whitespace-pre-line">{ask.data.answer}</p>
            {!!ask.data.facts.length && (
              <ul className="text-xs text-slate-500 dark:text-slate-400">
                {ask.data.facts.map((f) => (
                  <li key={f.key}>
                    {labelOf(f.key)}: {f.value} {f.unit} ({sourceLabel[f.source] ?? f.source})
                  </li>
                ))}
              </ul>
            )}
          </>
        )}
      </div>
    </Modal>
  );
};
