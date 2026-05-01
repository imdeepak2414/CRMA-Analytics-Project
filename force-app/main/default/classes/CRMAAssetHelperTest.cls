@IsTest
private class CRMAAssetHelperTest {
    
    // Mock class to simulate HTTP response
    private class CRMAAssetHttpMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            
            // Fake response body similar to Wave API response
            String responseBody = '{"label": "Test Dataset"}';
            res.setBody(responseBody);
            return res;
        }
    }
    
    @IsTest
    static void testGetRunScheduleAfterName_Dataset() {
        // Setup mock
        Test.setMock(HttpCalloutMock.class, new CRMAAssetHttpMock());
        
        // Example dataset Id (starts with 0Fb)
        String assetId = '0Fb123456789ABC';
        
        Test.startTest();
        String label = CRMARecipeSyncBatch.getRunScheduleAfterName(assetId);
        Test.stopTest();
        
        System.assertEquals('Test Dataset', label, 'Label should match mock response');
    }
    
    @IsTest
    static void testGetRunScheduleAfterName_Dataflow() {
        Test.setMock(HttpCalloutMock.class, new CRMAAssetHttpMock());
        
        String assetId = '02K123456789XYZ'; // Dataflow ID
        Test.startTest();
        String label = CRMARecipeSyncBatch.getRunScheduleAfterName(assetId);
        Test.stopTest();
        
        System.assertEquals('Test Dataset', label);
    }
    
    @IsTest
    static void testGetRunScheduleAfterName_Recipe() {
        Test.setMock(HttpCalloutMock.class, new CRMAAssetHttpMock());
        
        String assetId = '05v123456789LMN'; // Recipe ID
        Test.startTest();
        String label = CRMARecipeSyncBatch.getRunScheduleAfterName(assetId);
        Test.stopTest();
        
        System.assertEquals('Test Dataset', label);
    }
    
    @IsTest
    static void testGetRunScheduleAfterName_UnsupportedId() {
        Boolean exceptionThrown = false;
        try {
            CRMARecipeSyncBatch.getRunScheduleAfterName('999XYZ');
        } catch (Exception e) {
            exceptionThrown = true;
            System.assert(e.getMessage().contains('Unsupported asset type'), 'Expected unsupported asset type exception');
        }
        System.assert(exceptionThrown, 'Exception should be thrown for invalid ID');
    }
    
    @IsTest
    static void testGetRunScheduleAfterName_BlankId() {
        Boolean exceptionThrown = false;
        try {
            CRMARecipeSyncBatch.getRunScheduleAfterName('');
        } catch (Exception e) {
            exceptionThrown = true;
            System.assert(e.getMessage().contains('Asset ID cannot be blank'), 'Expected blank ID exception');
        }
        System.assert(exceptionThrown, 'Exception should be thrown for blank ID');
    }
}