import React, { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { pondsApi, reportsApi } from '../api/client';
import { buttonClass, Loaded, PageHeader, Panel, Stat } from '../components/common/Panel';
import { STATUSES } from '../components/common/StatusBadge';

const isPending = (status?: string) => status === 'queued' || status === 'running';

export const AnalyticsReports: React.FC = () => {
  const [jobId, setJobId] = useState('');
  const summaries = useQuery({ queryKey: ['summaries'], queryFn: pondsApi.summaries });
  const request = useMutation({ mutationFn: reportsApi.request, onSuccess: (job) => setJobId(job.job_id) });
  const job = useQuery({
    queryKey: ['report', jobId],
    queryFn: () => reportsApi.status(jobId),
    enabled: !!jobId,
    refetchInterval: (q) => (!q.state.data || isPending(q.state.data.status) ? 2000 : false),
  });
  const busy = request.isPending || (!!jobId && !job.error && (!job.data || isPending(job.data.status)));
  const error = request.error ?? job.error;

  return (
    <div className="space-y-4">
      <PageHeader title="Reports" note="A report of the ponds you can see, made from the recorded readings.">
        {(['pdf', 'xlsx'] as const).map((format) => (
          <button key={format} disabled={busy} onClick={() => request.mutate(format)} className={buttonClass}>
            {format === 'pdf' ? 'Make PDF' : 'Make Excel file'}
          </button>
        ))}
      </PageHeader>
      <div aria-live="polite" className="text-sm">
        {busy && 'Making the report…'}
        {error && <span className="text-risk-critical">Could not make the report: {error.message}</span>}
        {job.data?.status === 'failed' && <span className="text-risk-critical">The report failed: {job.data.error}</span>}
        {job.data?.status === 'completed' && job.data.download_url && (
          <a href={job.data.download_url} target="_blank" rel="noreferrer" className="font-bold underline text-teal-800 dark:text-teal-300">
            Download the report
          </a>
        )}
      </div>
      <Loaded query={summaries}>
        {(ponds) => (
          <Panel title="Ponds now" note="Feed conversion, disease counts and crop value are not recorded reliably enough to report.">
            <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
              {Object.entries(STATUSES).map(([key, { label }]) => (
                <Stat key={key} label={label} value={ponds.filter((p) => p.status === key).length} note={`Of ${ponds.length} ponds`} />
              ))}
            </div>
          </Panel>
        )}
      </Loaded>
    </div>
  );
};
