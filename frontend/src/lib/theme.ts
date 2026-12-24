import { useState } from 'react';

const root = document.documentElement;

export function useTheme() {
  const [isDark, setIsDark] = useState(root.classList.contains('dark'));
  const toggle = () => {
    root.classList.toggle('dark', !isDark);
    root.classList.toggle('light', isDark);
    setIsDark(!isDark);
  };
  return { isDark, toggle };
}
