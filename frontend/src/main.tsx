import React, { useState } from 'react';
import ReactDOM from 'react-dom/client';
import './index.css';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { RouterProvider } from '@tanstack/react-router';
import { useSession } from './api/session';
import { LoginPage } from './pages/LoginPage';
import { createAppRouter } from './router';

const newQueryClient = () =>
  new QueryClient({
    defaultOptions: { queries: { refetchOnWindowFocus: false, staleTime: 60_000, retry: false } },
  });

/** Cache and navigation belong to one sign-in and go away with it. */
const SignedIn: React.FC = () => {
  const [client] = useState(newQueryClient);
  const [router] = useState(createAppRouter);
  return (
    <QueryClientProvider client={client}>
      <RouterProvider router={router} />
    </QueryClientProvider>
  );
};

const Root: React.FC = () => {
  const session = useSession();
  return session ? <SignedIn key={session.id} /> : <LoginPage />;
};

async function start() {
  // Made-up answers for work on the interface alone. Never part of a build.
  if (import.meta.env.DEV && import.meta.env.VITE_USE_MSW === 'true') {
    const { worker } = await import('./mocks/browser');
    await worker.start({ onUnhandledRequest: 'bypass' });
  }
  ReactDOM.createRoot(document.getElementById('root')!).render(
    <React.StrictMode>
      <Root />
    </React.StrictMode>,
  );
}

void start();
