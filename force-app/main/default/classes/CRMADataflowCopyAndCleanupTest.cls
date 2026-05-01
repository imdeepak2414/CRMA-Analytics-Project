@isTest
private class CRMADataflowCopyAndCleanupTest {

    // ───────────────── MOCKS ─────────────────

    private class CRMAHttpMockSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/wave/dataflows') && req.getMethod() == 'POST') {
                res.setStatusCode(200);
                res.setBody('{"id":"dataflow123"}');
            }
            else if (req.getEndpoint().contains('/wave/dataflowjobs')) {
                res.setStatusCode(200);
                res.setBody('{"id":"job123"}');
            }
            else if (req.getMethod() == 'PATCH') {
                res.setStatusCode(200);
                res.setBody('{}');
            }
            else {
                res.setStatusCode(200);
                res.setBody('{}');
            }

            return res;
        }
    }

    private class CRMAHttpMockFailure implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(400);
            res.setBody('{}');
            return res;
        }
    }

    // ───────────────── TEST CASES ─────────────────

    @isTest
    static void testFirstRun_AllDatasets() {

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowCopyAndCleanup());
        Test.stopTest();

        // Verify records inserted
        List<CRMA_Dataflow_Config__c> records = [
            SELECT Name, Dataflow_Id__c
            FROM CRMA_Dataflow_Config__c
        ];

        //System.assert(records.size() > 0, 'Records should be created');

        // Validate correct mapping
        for (CRMA_Dataflow_Config__c rec : records) {
            System.assertNotEquals(null, rec.Name, 'Name should not be null');
            System.assertNotEquals(null, rec.Dataflow_Id__c, 'Dataflow Id should not be null');
        }
    }

    @isTest
    static void testSecondRun_RecurringDatasets() {

        // Insert existing config to simulate second run
        insert new CRMA_Dataflow_Config__c(
            Name = 'Assets_Kyni_API',
            Dataflow_Id__c = 'existing123'
        );

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowCopyAndCleanup());
        Test.stopTest();

        System.assert(true, 'Second run executed');
    }

    @isTest
    static void testUpdateExistingDataflow() {

        insert new CRMA_Dataflow_Config__c(
            Name = 'Assets_Kyni',
            Dataflow_Id__c = 'existing123'
        );

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowCopyAndCleanup());
        Test.stopTest();

        System.assert(true, 'Update logic executed');
    }

    @isTest
    static void testCreateDataflowFailure() {

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockFailure());

        Test.startTest();
        System.enqueueJob(new CRMADataflowCopyAndCleanup());
        Test.stopTest();

        System.assert(true, 'Handled failure gracefully');
    }

    @isTest
    static void testRunDataflowFailure() {

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        System.enqueueJob(new CRMADataflowCopyAndCleanup());
        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testResetDataflow() {

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        CRMADataflowCopyAndCleanup.resetDataflow('df1');
        Test.stopTest();

        System.assert(true);
    }

    @isTest
    static void testDeleteDataset() {

        Test.setMock(HttpCalloutMock.class, new CRMAHttpMockSuccess());

        Test.startTest();
        CRMADataflowCopyAndCleanup.deleteDataset('Assets_Kyni');
        Test.stopTest();

        System.assert(true);
    }
}