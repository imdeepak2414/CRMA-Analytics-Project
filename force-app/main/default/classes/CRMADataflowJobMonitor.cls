/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMADataflowJobMonitor
 * Author          : <YourName>
 * Created Date    : Mar 16, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Mar 16, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Mar 16, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class CRMADataflowJobMonitor implements Queueable, Database.AllowsCallouts {

    // ── DTO — holds all pending jobs as a single list ─────────────────────────
    public class MonitorArgs {
        public String jobId;
        public String dataflowId;
        public String sourceAlias;

        public MonitorArgs(String jobId, String dataflowId, String sourceAlias) {
            this.jobId        = jobId;
            this.dataflowId   = dataflowId;
            this.sourceAlias  = sourceAlias;
        }
    }

    private List<MonitorArgs> pendingJobs;

    private static final String NC          = 'callout:CRMA_SF_API';
    private static final String API_VERSION = 'v62.0';

    // ── Constructor accepts the full list ─────────────────────────────────────
    public CRMADataflowJobMonitor(List<MonitorArgs> pendingJobs) {
        this.pendingJobs = pendingJobs;
    }

    public void execute(QueueableContext context) {

        List<MonitorArgs> stillRunning = new List<MonitorArgs>();

        try {

            for (MonitorArgs args : pendingJobs) {

                HttpRequest req = new HttpRequest();
                req.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/dataflowjobs/' + args.jobId);
                req.setMethod('GET');
                req.setTimeout(120000);

                Http http = new Http();
                HttpResponse res  = http.send(req);

                System.debug('Dataflow Job Response (' + args.sourceAlias + '): ' + res.getBody());

                Map<String, Object> response =
                    (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                String status = (String) response.get('status');

                System.debug('Dataflow Status for ' + args.sourceAlias + ': ' + status);

                if (status == 'Success') {

                    System.debug('Completed: ' + args.sourceAlias + ' — cleaning up.');

                    // Step 1: Remove the edgemart reference so the dataset is no longer locked
                    CRMADataflowCopyAndCleanup.resetDataflow(
                        args.dataflowId
                    );

                    // Step 2: Now safe to delete the source dataset
                    CRMADataflowCopyAndCleanup.deleteDataset(args.sourceAlias);

                } else if (status == 'Running' || status == 'Queued') {

                    System.debug('Still running: ' + args.sourceAlias + ' — will re-check.');
                    stillRunning.add(args);

                } else {
                    System.debug('Failed/stopped for: ' + args.sourceAlias + ' — skipping cleanup.');
                }
            }

            // Single re-enqueue for all remaining jobs — never more than 1
            if (!stillRunning.isEmpty()) {
                System.enqueueJob(new CRMADataflowJobMonitor(stillRunning));
            } else {
                // ALL copy jobs are complete — now run recipes
                System.debug('All dataflow copy jobs completed. Triggering RecipeDataflowRunner...');
                System.enqueueJob(new RecipeDataflowRunner());
            }

        } catch (Exception e) {
            System.debug('Error monitoring dataflows: ' + e.getMessage());
        }
    }
}