@IsTest
private class CRMARecipeJobServiceTest {
    
    // Mock class to simulate successful HTTP callout
    private class CRMARecipeHttpMock_Success implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            String body = '{"source": {"id": "05v123ABC", "name": "Sales Recipe", "url": "/wave/recipes/05v123ABC"}}';
            res.setBody(body);
            return res;
        }
    }
    private class CRMARecipeHttpMock_Error implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(400);
            res.setBody('{"message":"Invalid Request"}');
            return res;
        }
    }
    
    @IsTest
    static void testGetCRMARecipes_Success() {
        Test.setMock(HttpCalloutMock.class, new CRMARecipeHttpMock_Success());
        String endpoint = '/services/data/v62.0/wave/recipes/05v123ABC?format=R3';
        Test.startTest();
        Map<String, String> result = CRMARecipeJobService.getCRMARecipes(endpoint);
        Test.stopTest();
        System.assertEquals('05v123ABC', result.get('recipeId'), 'Recipe ID should match the mock response');
        System.assertEquals('Sales Recipe', result.get('recipeName'), 'Recipe Name should match the mock response');
        System.assertEquals('/wave/recipes/05v123ABC', result.get('recipeUrl'), 'Recipe URL should match the mock response');
    }
    
    @IsTest
    static void testGetCRMARecipes_NullEndpoint() {
        Test.startTest();
        Map<String, String> result = CRMARecipeJobService.getCRMARecipes(null);
        Test.stopTest();
        System.assertEquals(true, result.isEmpty(), 'When endpoint is null, map should be empty');
    }
    
    @IsTest
    static void testGetCRMARecipes_ErrorResponse() {
        Test.setMock(HttpCalloutMock.class, new CRMARecipeHttpMock_Error());
        
        Boolean exceptionThrown = false;
        try {
            Test.startTest();
            CRMARecipeJobService.getCRMARecipes('/services/data/v62.0/wave/recipes/05vBAD');
            Test.stopTest();
        } catch (CalloutException ex) {
            exceptionThrown = true;
            System.assert(ex.getMessage().contains('Error fetching'), 'Should contain error message');
        }
        
        System.assert(exceptionThrown, 'Expected CalloutException for 400 response');
    }
}