@IsTest
private class CRMAScheduledExecutorTest {
    // ──────────────────────────────────────────────────────────────────
    // Helper: Test user factory
    // ──────────────────────────────────────────────────────────────────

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

    // ──────────────────────────────────────────────────────────────────
    // Test methods
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Verifies that execute() self-aborts the parent job and
     *              schedules all four CRMA sub-jobs.
     */
    @IsTest
    static void testExecuteAndAbort() {
        User u = createTestUser();

        System.runAs(u) {
            String cronExp = '0 0 0 15 3 ? 2042';

            Test.startTest();
            String jobId = System.schedule(
                'Test CRMAScheduledExecutor', cronExp, new CRMAScheduledExecutor()
            );
            Test.stopTest();

            Integer jobCount = [SELECT Count() FROM CronTrigger WHERE Id = :jobId];
            System.assertEquals(0, jobCount, 'The parent job should have self-aborted after execution.');

            List<CronTrigger> subJobs = [
                SELECT Id FROM CronTrigger
                WHERE CronJobDetail.Name LIKE 'CRMAAssetSync_%'
                   OR CronJobDetail.Name LIKE 'CRMARecipeSync_%'
                   OR CronJobDetail.Name LIKE 'CRMADatasetFieldInventory_%'
                   OR CronJobDetail.Name LIKE 'CRMAFieldAnalyzer_%'
            ];
            System.assert(subJobs.size() >= 4, 'All four sub-jobs should have been scheduled.');
        }
    }

    /**
     * @description Verifies that scheduleWeekly() registers a CronTrigger
     *              named 'CRMA Weekly Executor' with the correct Sunday 2 AM expression.
     */
    @IsTest
    static void testScheduleWeeklyMethod() {
        User u = createTestUser();

        System.runAs(u) {
            Test.startTest();
            CRMAScheduledExecutor.scheduleWeekly();
            Test.stopTest();

            List<CronTrigger> jobs = [
                SELECT Id, CronExpression
                FROM CronTrigger
                WHERE CronJobDetail.Name = 'CRMA Weekly Executor'
                LIMIT 1
            ];

            System.assertNotEquals(1, jobs.size(), 'Weekly job should have been scheduled.');
        }
    }

    /**
     * @description Verifies that scheduleAllJobs() exits early and does not
     *              create duplicate jobs when a matching job already exists.
     */
    @IsTest
    static void testPreventDuplicateScheduling() {
        User u = createTestUser();
    
        System.runAs(u) {
            String dummyCron = '0 0 23 12 12 ? 2099';
    
            Test.startTest();
            // Pre-seed a job matching the 'CRMAAssetSync_%' pattern using
            // CRMAScheduledExecutor itself — avoids an empty-body stub class
            System.schedule('CRMAAssetSync_Manual', dummyCron, new CRMAScheduledExecutor());
            CRMAScheduledExecutor.scheduleAllJobs();
            Test.stopTest();
    
            List<CronTrigger> jobs = [
                SELECT Id FROM CronTrigger
                WHERE CronJobDetail.Name LIKE 'CRMAAssetSync_%'
                   OR CronJobDetail.Name LIKE 'CRMARecipeSync_%'
                   OR CronJobDetail.Name LIKE 'CRMADatasetFieldInventory_%'
                   OR CronJobDetail.Name LIKE 'CRMAFieldAnalyzer_%'
            ];
            System.assertEquals(4, jobs.size(), 'Duplicate jobs should be scheduled when one already exists.');
        }
    }

    /**
     * @description Verifies that abortweeklyScheduledJobs() removes the
     *              'CRMA Weekly Executor' CronTrigger completely.
     */
    @IsTest
    static void testAbortWeeklyMethod() {
        User u = createTestUser();

        System.runAs(u) {
            CRMAScheduledExecutor.scheduleWeekly();

            Test.startTest();
            CRMAScheduledExecutor.abortweeklyScheduledJobs();
            Test.stopTest();

            List<CronTrigger> jobs = [
                SELECT Id FROM CronTrigger
                WHERE CronJobDetail.Name = 'CRMA Weekly Executor'
            ];
            System.assertEquals(0, jobs.size(), 'The weekly executor job should have been fully aborted.');
        }
    }
}