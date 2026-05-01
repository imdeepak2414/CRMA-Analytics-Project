@isTest
private class CRMADataflowJobMonitorTest {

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

    // ─── Mock: Queued → Success ────────────────────────────────────────────────
    private class MockQueuedThenSuccess implements HttpCalloutMock {

        private Integer callCount = 0;

        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);

            String endpoint = req.getEndpoint();
            String method   = req.getMethod();

            if (endpoint.contains('/wave/dataflowjobs/') && method == 'GET') {
                callCount++;
                res.setBody(callCount == 1 ? '{"status":"Queued"}' : '{"status":"Success"}');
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

    // ─── Mock: Running → Success ───────────────────────────────────────────────
    private class MockRunningThenSuccess implements HttpCalloutMock {

        private Integer callCount = 0;

        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);

            String endpoint = req.getEndpoint();
            String method   = req.getMethod();

            if (endpoint.contains('/wave/dataflowjobs/') && method == 'GET') {
                callCount++;
                res.setBody(callCount == 1 ? '{"status":"Running"}' : '{"status":"Success"}');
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

    // ─── Mock: Failed status ───────────────────────────────────────────────────
    private class MockFailed implements HttpCalloutMock {

        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"status":"Failed"}');
            return res;
        }
    }

    // ─── Mock: Malformed JSON → triggers catch block ───────────────────────────
    private class MockMalformedJson implements HttpCalloutMock {

        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('NOT_VALID_JSON{{{{');
            return res;
        }
    }

    // ─── Helper ───────────────────────────────────────────────────────────────
    private static List<CRMADataflowJobMonitor.MonitorArgs> getArgs() {
        return new List<CRMADataflowJobMonitor.MonitorArgs>{
            new CRMADataflowJobMonitor.MonitorArgs('job123', 'dataflow123', 'Assets_Kyni')
        };
    }


    // ─────────────────────────────────────────────────────────────────────────
    // Tests
    // ─────────────────────────────────────────────────────────────────────────

    /** Status = Success → resetDataflow + deleteDataset called. */
    @isTest
    static void testSuccessStatus() {
        Test.setMock(HttpCalloutMock.class, new MockSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowJobMonitor(getArgs()));
        Test.stopTest();
    }

    /** Status = Queued → re-enqueued; covers Queued branch. */
    @isTest
    static void testQueuedStatus() {
        Test.setMock(HttpCalloutMock.class, new MockQueuedThenSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowJobMonitor(getArgs()));
        Test.stopTest();
    }

    /** Status = Running → re-enqueued; covers Running branch. */
    @isTest
    static void testRunningThenSuccess() {
        Test.setMock(HttpCalloutMock.class, new MockRunningThenSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowJobMonitor(getArgs()));
        Test.stopTest();
    }

    /** Status = Failed → skips cleanup; covers else branch. */
    @isTest
    static void testFailedStatus() {
        Test.setMock(HttpCalloutMock.class, new MockFailed());

        Test.startTest();
        System.enqueueJob(new CRMADataflowJobMonitor(getArgs()));
        Test.stopTest();
    }

    /**
     * Malformed JSON → JSON.deserializeUntyped throws →
     * exercises the catch(Exception e) block.
     */
    @isTest
    static void testExceptionHandling() {
        Test.setMock(HttpCalloutMock.class, new MockMalformedJson());

        Test.startTest();
        System.enqueueJob(new CRMADataflowJobMonitor(getArgs()));
        Test.stopTest();
    }
}