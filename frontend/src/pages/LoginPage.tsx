import React, { useState } from 'react';
import { ArrowRight, Moon, Sun } from 'lucide-react';
import { ApiError, authApi } from '../api/client';
import { startSession } from '../api/session';
import { buttonClass, fieldClass, labelClass } from '../components/common/Panel';
import { useTheme } from '../lib/theme';

export const LoginPage: React.FC = () => {
  const { isDark, toggle } = useTheme();
  const [mode, setMode] = useState<'password' | 'code'>('password');
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [phone, setPhone] = useState('');
  const [code, setCode] = useState('');
  const [requestId, setRequestId] = useState('');
  const [isBusy, setIsBusy] = useState(false);
  const [error, setError] = useState('');

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    setIsBusy(true);
    setError('');
    try {
      if (mode === 'code' && !requestId) {
        setRequestId((await authApi.requestCode(phone)).request_id);
        return;
      }
      const signedIn =
        mode === 'password'
          ? await authApi.password(username, password)
          : await authApi.verifyCode(phone, requestId, code);
      if (signedIn.role === 'farmer') {
        setError('This dashboard is for officers and analysts. Farmers use the AquaVerse phone app.');
        return;
      }
      startSession({ token: signedIn.access_token, username: signedIn.name || username, role: signedIn.role });
    } catch (e) {
      setError(e instanceof ApiError ? e.message : 'The server cannot be reached. Check your connection.');
    } finally {
      setIsBusy(false);
    }
  };

  const switchTo = (next: typeof mode) => {
    setMode(next);
    setRequestId('');
    setCode('');
    setError('');
  };

  return (
    <div className="min-h-screen bg-surface-base text-ocean-900 dark:bg-surface-darkBase dark:text-slate-100 flex items-center justify-center p-4">
      <button
        onClick={toggle}
        aria-label={isDark ? 'Use light colours' : 'Use dark colours'}
        className="absolute top-6 right-6 p-2 instrument-card rounded-lg"
      >
        {isDark ? <Sun className="w-4 h-4" /> : <Moon className="w-4 h-4" />}
      </button>

      <div className="w-full max-w-md instrument-card p-8 rounded-2xl shadow-card-elevated space-y-6">
        <div>
          <h1 className="font-bold text-2xl">AquaVerse</h1>
          <p className="text-sm text-slate-600 dark:text-slate-400">Sign in to the district dashboard</p>
        </div>

        <div className="flex rounded-lg bg-surface-cardSubtle dark:bg-surface-darkCardAlt p-1 border border-surface-border dark:border-surface-darkBorder text-sm font-semibold">
          {(['password', 'code'] as const).map((m) => (
            <button
              key={m}
              onClick={() => switchTo(m)}
              aria-pressed={mode === m}
              className={`flex-1 py-1.5 rounded ${mode === m ? 'bg-teal-700 text-white' : ''}`}
            >
              {m === 'password' ? 'Username' : 'Phone code'}
            </button>
          ))}
        </div>

        {error && (
          <p role="alert" className="p-3 bg-risk-criticalBg border border-risk-criticalBorder rounded-lg text-sm text-risk-critical">
            {error}
          </p>
        )}

        <form onSubmit={submit} className="space-y-4">
          {mode === 'password' ? (
            <>
              <label className={labelClass}>
                <span>Username</span>
                <input value={username} onChange={(e) => setUsername(e.target.value)} autoComplete="username" required className={fieldClass} />
              </label>
              <label className={labelClass}>
                <span>Password</span>
                <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} autoComplete="current-password" required className={fieldClass} />
              </label>
            </>
          ) : (
            <>
              <label className={labelClass}>
                <span>Mobile number</span>
                <input type="tel" value={phone} onChange={(e) => setPhone(e.target.value)} autoComplete="tel" required readOnly={!!requestId} className={fieldClass} />
              </label>
              {requestId && (
                <label className={labelClass}>
                  <span>6-digit code from the message</span>
                  <input value={code} onChange={(e) => setCode(e.target.value)} inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" required autoFocus className={fieldClass} />
                </label>
              )}
            </>
          )}
          <button type="submit" disabled={isBusy} className={`${buttonClass} w-full flex items-center justify-center gap-2`}>
            {mode === 'code' && !requestId ? 'Send code' : 'Sign in'}
            <ArrowRight className="w-4 h-4" />
          </button>
        </form>
      </div>
    </div>
  );
};
