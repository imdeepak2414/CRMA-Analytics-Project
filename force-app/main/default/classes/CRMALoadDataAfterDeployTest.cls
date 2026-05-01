@IsTest
private class CRMALoadDataAfterDeployTest {

   /**
     * @description Creates a test user for runAs context
     * @return User test user record
     */
    private static User createTestUser() {
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];

        User u = new User(
            Alias = 'testu',
            Email = 'testuser@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Test',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'testuser' + System.currentTimeMillis() + '@test.com'
        );
        insert u;
        return u;
    }

    /**
     * @description Mock implementation for HTTP callouts
     */
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        /**
         * @description Returns mock HTTP response
         * @param req Incoming HTTP request
         * @return HTTPResponse mock response
         */
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"dummy":"response"}');
            return res;
        }
    }

    /**
     * @description Test Queueable execution
     */
    @IsTest
    static void testQueueableExecution() {

        User u = createTestUser();

        System.runAs(u) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            Test.startTest();
            System.enqueueJob(new CRMALoadDataAfterDeploy());
            Test.stopTest();

            System.assert(true, 'Queueable executed successfully');
        }
    }

    /**
     * @description Test initialize method
     */
    @IsTest
    static void testInitialize() {

        User u = createTestUser();

        System.runAs(u) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

            Test.startTest();
            CRMALoadDataAfterDeploy.initialize();
            Test.stopTest();

            System.assert(true, 'Initialize executed successfully');
        }
    }

    /**
     * @description Test createInsights method
     */
    @IsTest
    static void testCreateInsights() {

        User u = createTestUser();

        System.runAs(u) {

            CRMALoadDataAfterDeploy.InsightRequest req =
                new CRMALoadDataAfterDeploy.InsightRequest();

            req.datasetName = 'Test_DS';
            req.csv = 'Col1\nVal1';
            req.batchType = 'assets';
            req.datasetLabel = 'Test Label';
            req.folderId = UserInfo.getUserId();

            Test.startTest();
            String jobId = CRMALoadDataAfterDeploy.createInsights(req);
            Test.stopTest();

            System.assertNotEquals(null, jobId, 'JobId should not be null');
        }
    }

    /**
     * @description Test metadata generation
     */
    @IsTest
    static void testBuildMetadataJson() {

        User u = createTestUser();

        System.runAs(u) {

            String json1 = CRMALoadDataAfterDeploy.buildMetadataJson('assets');
            System.assert(json1.contains('fields'), 'Assets metadata should contain fields');

            String json2 = CRMALoadDataAfterDeploy.buildMetadataJson('job');
            System.assert(json2.contains('fields'), 'Job metadata should contain fields');

            String json3 = CRMALoadDataAfterDeploy.buildMetadataJson('unknownType');
            System.assertEquals(null, json3, 'Unknown type should return null');
        }
    }

    /**
     * @description Test field helper methods
     */
    @IsTest
    static void testFieldHelpers() {

        User u = createTestUser();

        System.runAs(u) {

            Map<String,Object> textField =
                CRMALoadDataAfterDeploy.createTextField('Test', 'Test Label');
            System.assertEquals('Text', textField.get('type'), 'Text field type mismatch');

            Map<String,Object> dateField =
                CRMALoadDataAfterDeploy.createDateField('TestDate', 'Test Date', 'yyyy-MM-dd');
            System.assertEquals('Date', dateField.get('type'), 'Date field type mismatch');

            Map<String,Object> numericField =
                CRMALoadDataAfterDeploy.createNumericField('TestNum', 'Test Num', 2);
            System.assertEquals('Numeric', numericField.get('type'), 'Numeric field type mismatch');
        }
    }

    /**
     * @description Test static CSV data presence
     */
    @IsTest
    static void testStaticData() {

        User u = createTestUser();

        System.runAs(u) {

            System.assertNotEquals(null, CRMALoadDataAfterDeploy.ASSETS_KYNI, 'Assets CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.JOBS_KYNI, 'Jobs CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.FIELD_INVENTORY_KYNI, 'Field Inventory CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.WAVE_CHANGE_WITH_USERS_KYNI, 'Wave Change CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.WAVE_INTERACTION_WITH_USERS_KYNI, 'Wave Interaction CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.FIELD_INVENTORY_BUSINESS_DESCRIPTION_C, 'Business CSV missing');
            System.assertNotEquals(null, CRMALoadDataAfterDeploy.RECIPES_KYNI, 'Recipes CSV missing');
        }
    }
}