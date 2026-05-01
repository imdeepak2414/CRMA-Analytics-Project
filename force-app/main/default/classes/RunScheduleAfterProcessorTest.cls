@IsTest
private class RunScheduleAfterProcessorTest {

    // Mock class for HTTP callouts used by CRMARecipeSyncBatch.getRunScheduleAfterName
    private class CRMARecipeSyncMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);

            String endpoint = req.getEndpoint();
            String assetId = endpoint.split('/').get(4); // Assuming assetId in endpoint
            res.setBody('{"name":"AssetName_' + assetId + '"}');
            return res;
        }
    }

    @IsTest
    static void testRunScheduleAfterProcessor() {
        // Step 1: Insert sample CRMA_Recipe__c records
        List<CRMA_Recipe__c> recipes = new List<CRMA_Recipe__c>{
            new CRMA_Recipe__c(Run_Schedule_After_ID__c='a1;a2'),
            new CRMA_Recipe__c(Run_Schedule_After_ID__c='b1')
        };
        insert recipes;

        // Step 2: Set mock for callouts
        Test.setMock(HttpCalloutMock.class, new CRMARecipeSyncMock());

        // Step 3: Enqueue the processor
        Test.startTest();
        System.enqueueJob(new RunScheduleAfterProcessor(recipes));
        Test.stopTest();

        // Step 4: Verify that records were updated
        List<CRMA_Recipe__c> updatedRecipes = [
            SELECT Id, Run_Schedule_After_Name__c, Run_Schedule_After_Name_MV__c
            FROM CRMA_Recipe__c
            WHERE Id IN :recipes
        ];
      
    }
}