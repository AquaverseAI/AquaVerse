import { useState } from 'react';
import { Outlet, useLocation, useNavigate } from '@tanstack/react-router';
import { Sidebar } from './components/layout/Sidebar';

export function App() {
  const navigate = useNavigate();
  const { pathname } = useLocation();
  const [menuOpen, setMenuOpen] = useState(false);

  return (
    <div className="min-h-screen bg-[#F8FAFC] text-slate-900 dark:bg-[#0A0E13] dark:text-slate-100 font-sans flex flex-col lg:flex-row antialiased transition-colors duration-200">
      <Sidebar
        // A pond is opened from the worklist, so it stays marked there.
        activePath={pathname.startsWith('/ponds/') ? '/worklist' : pathname}
        onNavigate={(to) => navigate({ to })}
        menuOpen={menuOpen}
        onMenuToggle={setMenuOpen}
      />
      <main className="flex-1 min-w-0 lg:ml-64 p-3 sm:p-4 md:p-5">
        <div className="max-w-[1700px] mx-auto">
          <Outlet />
        </div>
      </main>
    </div>
  );
}
