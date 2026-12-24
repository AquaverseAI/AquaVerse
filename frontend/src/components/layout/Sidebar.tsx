import React from 'react';
import { Database, FileText, LayoutDashboard, ListFilter, LogOut, Menu, Moon, Radio, ShieldCheck, Sun, X } from 'lucide-react';
import { signOut } from '../../api/client';
import { useSession } from '../../api/session';
import { useTheme } from '../../lib/theme';

const PAGES = [
  { to: '/', label: 'Map', icon: LayoutDashboard },
  { to: '/worklist', label: 'Worklist', icon: ListFilter },
  { to: '/broadcaster', label: 'Advisories', icon: Radio },
  { to: '/dataquality', label: 'Data quality', icon: Database },
  { to: '/analytics', label: 'Reports', icon: FileText },
  { to: '/modelops', label: 'Models', icon: ShieldCheck },
] as const;

const ROLES: Record<string, string> = { staff: 'Extension officer', admin: 'Administrator' };

interface SidebarProps {
  activePath: string;
  onNavigate: (to: (typeof PAGES)[number]['to']) => void;
  menuOpen: boolean;
  onMenuToggle: (open: boolean) => void;
}

export const Sidebar: React.FC<SidebarProps> = ({ activePath, onNavigate, menuOpen, onMenuToggle }) => {
  const session = useSession();
  const { isDark, toggle } = useTheme();
  const iconButton = 'p-2 rounded-lg hover:bg-slate-200/60 dark:hover:bg-slate-800';

  return (
    <>
      <div className="lg:hidden flex items-center justify-between p-3 bg-surface-card dark:bg-surface-darkCard border-b border-surface-border dark:border-surface-darkBorder sticky top-0 z-40">
        <span className="font-bold">AquaVerse</span>
        <button onClick={() => onMenuToggle(!menuOpen)} aria-label="Menu" aria-expanded={menuOpen} className={iconButton}>
          {menuOpen ? <X className="w-5 h-5" /> : <Menu className="w-5 h-5" />}
        </button>
      </div>
      {menuOpen && <div className="fixed inset-0 bg-ocean-950/40 z-40 lg:hidden" onClick={() => onMenuToggle(false)} />}

      <aside
        className={`fixed inset-y-0 left-0 z-50 w-64 bg-surface-card dark:bg-surface-darkCard border-r border-surface-border dark:border-surface-darkBorder flex flex-col transition-transform lg:visible lg:translate-x-0 ${
          menuOpen ? 'translate-x-0' : 'invisible -translate-x-full'
        }`}
      >
        <div className="p-5 font-bold text-lg text-ocean-900 dark:text-slate-100">AquaVerse</div>
        <nav className="flex-1 px-3 space-y-1 overflow-y-auto">
          {PAGES.map(({ to, label, icon: Icon }) => (
            <button
              key={to}
              onClick={() => {
                onNavigate(to);
                onMenuToggle(false);
              }}
              aria-current={activePath === to ? 'page' : undefined}
              className={`w-full flex items-center gap-3 p-2.5 rounded-xl text-left text-sm font-semibold ${
                activePath === to
                  ? 'bg-teal-50 dark:bg-teal-950/40 text-teal-800 dark:text-teal-300'
                  : 'text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-white/[0.04]'
              }`}
            >
              <Icon className="w-4 h-4 shrink-0" />
              {label}
            </button>
          ))}
        </nav>
        <div className="p-4 border-t border-surface-border dark:border-surface-darkBorder flex items-center justify-between gap-2">
          <div className="min-w-0 text-sm">
            <div className="font-bold truncate">{session?.username}</div>
            <div className="text-xs text-slate-500 dark:text-slate-400">{ROLES[session?.role ?? '']}</div>
          </div>
          <div className="flex shrink-0">
            <button onClick={toggle} aria-label={isDark ? 'Use light colours' : 'Use dark colours'} className={iconButton}>
              {isDark ? <Sun className="w-4 h-4" /> : <Moon className="w-4 h-4" />}
            </button>
            <button onClick={signOut} aria-label="Sign out" title="Sign out" className={iconButton}>
              <LogOut className="w-4 h-4" />
            </button>
          </div>
        </div>
      </aside>
    </>
  );
};
