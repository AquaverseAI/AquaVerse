import React, { useEffect, useRef } from 'react';
import { X } from 'lucide-react';

export const Modal: React.FC<{ title: string; onClose: () => void; children: React.ReactNode }> = ({ title, onClose, children }) => {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => ref.current?.showModal(), []);
  return (
    <dialog
      ref={ref}
      onClose={onClose}
      aria-label={title}
      className="instrument-card rounded-2xl max-w-xl w-full p-6 text-ocean-900 dark:text-slate-100 backdrop:bg-ocean-950/50"
    >
      <div className="flex items-center justify-between mb-4">
        <h2 className="font-bold">{title}</h2>
        <button onClick={() => ref.current?.close()} aria-label="Close" className="p-2">
          <X className="w-5 h-5" />
        </button>
      </div>
      {children}
    </dialog>
  );
};
