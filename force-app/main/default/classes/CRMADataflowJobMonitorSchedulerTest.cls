@isTest
private class CRMADataflowJobMonitorSchedulerTest {

    // ─── Mock: Full SUCCESS ────────────────────────────────────────────────────
    private class MockSuccess implements HttpCalloutMock {

        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);

            String endpoint = req.getEndpoint();
            String method   = req.getMethod();

            if (endpoint.contains('/wave/dataflowjobs/') && method == 'GET') {
                res.setBody('{"status":"Success"}');
            }
            else if (endpoint.contains('/wave/dataflows/') && method == 'PATCH') {
                res.setBody('{"id":"dataflow123"}');
            }
            else if (endpoint.contains('/wave/datasets/') && method == 'DELETE') {
                res.setBody('{}');
            }
            else {
                res.setBody('{}');
            }

            return res;
        }
    }

    // ─── Helper: builds a MonitorArgs list ────────────────────────────────────
    private static List<CRMADataflowJobMonitor.MonitorArgs> getArgs() {
        return new List<CRMADataflowJobMonitor.MonitorArgs>{
            new CRMADataflowJobMonitor.MonitorArgs('job123', 'dataflow123', 'Assets_Kyni')
        };
    }

    // ─── Helper: builds cron expression N minutes from now ────────────────────
    private static String buildCron(Integer minutesFromNow) {
        Datetime fireAt = Datetime.now().addMinutes(minutesFromNow);
        return String.format(
            '0 {0} {1} {2} {3} ? {4}',
            new List<Object>{
                fireAt.minute(),
                fireAt.hour(),
                fireAt.day(),
                fireAt.month(),
                fireAt.year()
            }
        );
    }


    // ─────────────────────────────────────────────────────────────────────────
    // Tests
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Core path:
     * Scheduler fires → aborts itself → enqueues CRMADataflowJobMonitor.
     * Test.stopTest() flushes both the scheduled job and the queued job.
     */
    @isTest
    static void testSchedulerFiresAndEnqueuesMonitor() {

        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();

        CRMADataflowJobMonitorScheduler scheduler =
            new CRMADataflowJobMonitorScheduler(getArgs());

        System.schedule(
            'TestScheduler_' + Datetime.now().getTime(),
            buildCron(1),
            scheduler
        );

        Test.stopTest(); // fires scheduled job + flushes enqueued Queueable
    }

    /**
     * Verifies that scheduling with an empty list does not throw —
     * the Queueable is still enqueued but exits immediately (no jobs to poll).
     */
    @isTest
    static void testSchedulerWithEmptyArgs() {

        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();

        CRMADataflowJobMonitorScheduler scheduler =
            new CRMADataflowJobMonitorScheduler(
                new List<CRMADataflowJobMonitor.MonitorArgs>()
            );

        System.schedule(
            'TestSchedulerEmpty_' + Datetime.now().getTime(),
            buildCron(1),
            scheduler
        );

        Test.stopTest();
    }

    /**
     * Verifies the scheduler can handle multiple MonitorArgs
     * (multiple datasets) in a single run.
     */
    @isTest
    static void testSchedulerWithMultipleArgs() {

        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        List<CRMADataflowJobMonitor.MonitorArgs> args =
            new List<CRMADataflowJobMonitor.MonitorArgs>{
                new CRMADataflowJobMonitor.MonitorArgs('job001', 'df001', 'Assets_Kyni'),
                new CRMADataflowJobMonitor.MonitorArgs('job002', 'df002', 'Jobs_Kyni'),
                new CRMADataflowJobMonitor.MonitorArgs('job003', 'df003', 'Field_Inventory_Kyni')
            };

        Test.startTest();

        System.schedule(
            'TestSchedulerMulti_' + Datetime.now().getTime(),
            buildCron(1),
            new CRMADataflowJobMonitorScheduler(args)
        );

        Test.stopTest();
    }
}