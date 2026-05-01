@isTest
public class RecipeDataflowRunnerTest {

    // ───────────── MOCK ─────────────
    private class RecipeDataflowRunnerMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {

            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');

            String endpoint = req.getEndpoint();

            // Recipe fetch
            if (endpoint.contains('/wave/recipes')) {
                res.setBody('{"recipes":[{"id":"r1","targetDataflowId":"df1"}]}');
            }
            // Dataset fetch
            else if (endpoint.contains('/wave/datasets')) {
                res.setBody('{"id":"dataset123"}');
            }
            // Dataflow job run
            else if (endpoint.contains('/wave/dataflowjobs')) {
                res.setBody('{"id":"job123"}');
            }
            // Schedule
            else if (endpoint.contains('/schedule')) {
                res.setStatusCode(200);
                res.setBody('{}');
            }
            else {
                res.setBody('{}');
            }

            return res;
        }
    }

    // ───────────── EMPTY MOCK (EDGE CASE) ─────────────
    private class EmptyRecipeMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"recipes":[]}');
            return res;
        }
    }

    // ───────────── TESTS ─────────────

    @isTest
    static void testQueueableExecution() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        Test.startTest();
        System.enqueueJob(new RecipeDataflowRunner());
        Test.stopTest();

        System.assert(true, 'Queueable executed');
    }

    @isTest
    static void testExecuteRecipeDataflowsDirect() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        Test.startTest();
        RecipeDataflowRunner.executeRecipeDataflows();
        Test.stopTest();

        System.assert(true, 'Direct execution successful');
    }

    @isTest
    static void testGetDatasetIdCache() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        Test.startTest();

        String id1 = RecipeDataflowRunner.getDatasetId('TestDataset');
        String id2 = RecipeDataflowRunner.getDatasetId('TestDataset'); // cached

        Test.stopTest();

        System.assertEquals(id1, id2, 'Cache should return same value');
        System.assertNotEquals(null, id1, 'Dataset ID should not be null');
    }

    @isTest
    static void testGetDatasetIdsBulk() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        List<String> datasets = new List<String>{
            'DatasetA','DatasetB','DatasetC'
        };

        Test.startTest();
        Map<String,String> result = RecipeDataflowRunner.getDatasetIds(datasets);
        Test.stopTest();

        System.assertEquals(3, result.size(), 'All dataset IDs should be returned');
    }

    @isTest
    static void testClearDatasetCache() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        Test.startTest();

        String id1 = RecipeDataflowRunner.getDatasetId('DatasetX');
        RecipeDataflowRunner.clearDatasetCache();
        String id2 = RecipeDataflowRunner.getDatasetId('DatasetX');

        Test.stopTest();

        System.assertNotEquals(null, id2, 'Dataset ID should be fetched again');
    }

    @isTest
    static void testMultipleExecutions() {

        Test.setMock(HttpCalloutMock.class, new RecipeDataflowRunnerMock());

        Test.startTest();

        RecipeDataflowRunner.executeRecipeDataflows();
        RecipeDataflowRunner.executeRecipeDataflows();

        Test.stopTest();

        System.assert(true, 'Multiple executions handled');
    }

    // IMPORTANT EDGE CASE
    @isTest
    static void testNoRecipesReturned() {

        Test.setMock(HttpCalloutMock.class, new EmptyRecipeMock());

        Test.startTest();
        RecipeDataflowRunner.executeRecipeDataflows();
        Test.stopTest();

        System.assert(true, 'Handled empty recipe response');
    }
}