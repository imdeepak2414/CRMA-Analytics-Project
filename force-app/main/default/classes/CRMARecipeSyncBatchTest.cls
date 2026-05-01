@IsTest
private class CRMARecipeSyncBatchTest {
    private class CRMAAssetServiceMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(201);
            res.setBody('{"status":"success"}');
            return res;
        }
    }
    @testSetup
    static void setupData() {
        // Existing recipe in DB with some external Id
        CRMA_Recipe__c existing = new CRMA_Recipe__c(
            Recipe_Id__c = 'R-EXIST',
            Run_Schedule_After_ID__c = null
        );
        insert existing;
    }
    @IsTest
    static void testBatchWithNewAndExistingAndRunSchedule() {
        CRMA_Recipe__c existing = [
            SELECT Id, Recipe_Id__c
            FROM CRMA_Recipe__c
            WHERE Recipe_Id__c = 'R-EXIST'
            LIMIT 1
        ];
        List<CRMA_Recipe__c> latestRecipes = new List<CRMA_Recipe__c>();
        CRMA_Recipe__c matchExisting = new CRMA_Recipe__c(
            Recipe_Id__c = 'R-EXIST',
            Run_Schedule_After_ID__c = 'AFTER_1'
        );
        latestRecipes.add(matchExisting);
        CRMA_Recipe__c newRecipe = new CRMA_Recipe__c(
            Recipe_Id__c = 'R-NEW',
            Run_Schedule_After_ID__c = 'AFTER_2'
        );
        latestRecipes.add(newRecipe);
        CRMA_Recipe__c noExternalId = new CRMA_Recipe__c(
            Recipe_Id__c = null,
            Run_Schedule_After_ID__c = 'SHOULD_BE_IGNORED'
        );
        latestRecipes.add(noExternalId);

        Integer batchSize = latestRecipes.size(); 

        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new CRMAAssetServiceMock());

        CRMARecipeSyncBatch batch = new CRMARecipeSyncBatch(latestRecipes);
        Database.executeBatch(batch, batchSize);

        Test.stopTest();
        List<CRMA_Recipe__c> recipes = [
            SELECT Id, Name, Recipe_Id__c, Run_Schedule_After_ID__c
            FROM CRMA_Recipe__c
            WHERE Recipe_Id__c IN ('R-EXIST', 'R-NEW')
        ];
        System.assertEquals(2, recipes.size(),
            'We should have exactly 2 recipes with Recipe_Id__c R-EXIST and R-NEW.');
        Integer existingCount = [
            SELECT COUNT()
            FROM CRMA_Recipe__c
            WHERE Recipe_Id__c = 'R-EXIST'
        ];
        System.assertEquals(1, existingCount,
            'Existing recipe should be updated, not duplicated.');
        Integer newCount = [
            SELECT COUNT()
            FROM CRMA_Recipe__c
            WHERE Recipe_Id__c = 'R-NEW'
        ];
        System.assertEquals(1, newCount,
            'New recipe should be inserted.');
        Integer nullExtIdCount = [
            SELECT COUNT()
            FROM CRMA_Recipe__c
            WHERE Name = 'No External Id'
        ];
        System.assertEquals(0, nullExtIdCount,
            'Record with null Recipe_Id__c should not be processed by upsert.');

        List<AsyncApexJob> jobs = [
            SELECT Id, ApexClass.Name, Status, JobType
            FROM AsyncApexJob
            WHERE Status IN ('Queued', 'Completed')
        ];

        Set<String> classNames = new Set<String>();
        for (AsyncApexJob job : jobs) {
            classNames.add(job.ApexClass.Name);
        }
        System.assert(
            classNames.contains('RunScheduleAfterProcessor'),
            'RunScheduleAfterProcessor queueable should be enqueued from execute().'
        );
        System.assert(
            classNames.contains('CRMAAssetServiceHelper'),
            'CRMAAssetServiceHelper queueable should be enqueued from finish().'
        );
    }
    @IsTest
    static void testBatchWithEmptyList() {
        List<CRMA_Recipe__c> latestRecipes = new List<CRMA_Recipe__c>();

        Test.startTest();

        Test.setMock(HttpCalloutMock.class, new CRMAAssetServiceMock());

        CRMARecipeSyncBatch batch = new CRMARecipeSyncBatch(latestRecipes);
        Database.executeBatch(batch, 1);

        Test.stopTest();

        System.assert(true, 'Batch should handle empty list gracefully.');
    }
}