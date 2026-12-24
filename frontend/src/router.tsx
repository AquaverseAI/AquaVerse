import { createRootRoute, createRoute, createRouter } from '@tanstack/react-router';
import { App } from './App';
import { AdvisoryBroadcaster } from './pages/AdvisoryBroadcaster';
import { AnalyticsReports } from './pages/AnalyticsReports';
import { DataQuality } from './pages/DataQuality';
import { DistrictMap } from './pages/DistrictMap';
import { ModelOperations } from './pages/ModelOperations';
import { PondDeepDive } from './pages/PondDeepDive';
import { TriageWorklist } from './pages/TriageWorklist';

const root = createRootRoute({ component: App });
const pond = createRoute({
  getParentRoute: () => root,
  path: '/ponds/$pondId',
  component: function PondRoute() {
    const { pondId } = pond.useParams();
    return <PondDeepDive key={pondId} pondId={pondId} />;
  },
});
const routeTree = root.addChildren([
  createRoute({ getParentRoute: () => root, path: '/', component: DistrictMap }),
  createRoute({ getParentRoute: () => root, path: '/worklist', component: TriageWorklist }),
  pond,
  createRoute({ getParentRoute: () => root, path: '/modelops', component: ModelOperations }),
  createRoute({ getParentRoute: () => root, path: '/broadcaster', component: AdvisoryBroadcaster }),
  createRoute({ getParentRoute: () => root, path: '/dataquality', component: DataQuality }),
  createRoute({ getParentRoute: () => root, path: '/analytics', component: AnalyticsReports }),
]);

export const createAppRouter = () => createRouter({ routeTree });

declare module '@tanstack/react-router' {
  interface Register {
    router: ReturnType<typeof createAppRouter>;
  }
}
