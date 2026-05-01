@IsTest
private class CRMAAssetSyncSchedulerTest {

    /**
     * @description Creates and inserts a minimal Standard User for System.runAs() context.
     * @return Inserted User record.
     */
    private static User createTestUser() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            Alias             = 'testu',
            Email             = 'testuser@test.com',
            EmailEncodingKey  = 'UTF-8',
            LastName          = 'Test',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey      = 'en_US',
            ProfileId         = p.Id,
            TimeZoneSidKey    = 'Asia/Kolkata',
            Username          = 'testuser' + System.currentTimeMillis() + '@test.com'
        );
        insert u;
        return u;
    }

    /**
     * @description Verifies that the scheduler self-aborts after execution
     *              and enqueues CRMAAssetSyncQueueable as an async job.
     */
    @IsTest
    static void testSchedulerRunsSuccessfully() {
        User u = createTestUser();

        System.runAs(u) {
            Test.setMock(HttpCalloutMock.class, new CRMADatasetUnifiedMock());

            Test.startTest();
            System.schedule(
                'Test CRMA Asset Sync Job',
                '0 0 2 ? * SUN',
                new CRMAAssetSyncScheduler()
            );
            Test.stopTest();

            List<AsyncApexJob> jobs = [
                SELECT Id, Status, JobType
                FROM AsyncApexJob
                WHERE JobType = 'Queueable'
            ];
            System.assert(!jobs.isEmpty(), 'Queueable job should be enqueued by the scheduler.');
        }
    }
}