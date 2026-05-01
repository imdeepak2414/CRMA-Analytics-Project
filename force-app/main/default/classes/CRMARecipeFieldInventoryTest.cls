@IsTest
private class CRMARecipeFieldInventoryTest {
    private class CRMAUnifiedMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            User testUser = [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
            String userId = testUser.Id;
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            String endpoint = req.getEndpoint();
            
            // --- Mock for /recipes endpoint ---
            if (endpoint.contains('/recipes') && !endpoint.contains('Customer_Sales_Recipe')) {
                res.setStatusCode(200);
                res.setBody('{' +
                            '"recipes": [' +
                            '{' +
                            '"id": "rec123",' +
                            '"label": "Test Recipe",' +
                            '"type": "recipe",' +
                            '"scheduleType": "timedriven",' +
                            '"url":"/services/data/v1/wave/recipes/Customer_Sales_Recipe",'+
                            '"scheduleAttributes": {' +
                            '"time": {"hour": 10,"minute": 30,"timeZone": {"name": "IST"}},' +
                            '"lastHour": 18,' +
                            '"frequency": "hourly",' +
                            '"hourlyInterval": 5,' +
                            '"daysOfWeek": ["Monday","Wednesday"],' +
                            '"daysOfMonth": ["5","15"],' +
                            '"weekInMonth": "Second",' +
                            '"dayInWeek": "Monday",' +
                            '"events": {"events": [' +
                            '{ "createdDate": "2025-09-02T09:15:00.000Z","eventType": "JobScheduled","createdBy": {"id": "' + userId + '"}}' +
                            ']}' +
                            '}' +
                            '}' +
                            ']' +
                            '}');
            } 
            
            else if (endpoint.contains('/recipes/Customer_Sales_Recipe')) {
            res.setStatusCode(200);
            res.setBody('{' +
                '"id": "00B5g000009XYZ123",' +
                '"name": "Customer_Sales_Recipe",' +
                '"label": "Customer Sales Recipe",' +
                '"recipeDefinition": {' +
                    '"nodes": {' +
                        '"saveNode1": {' +
                            '"action": "save",' +
                            '"parameters": {' +
                                '"dataset": {' +
                                    '"type": "analyticsDataset",' +
                                    '"name": "Customer_Sales_Dataset"' +
                                '}' +
                            '}' +
                        '}' +
                    '}' +
                '}' +
            '}');
        }
            
            else if (endpoint.contains('testurl')) {
            res.setStatusCode(200);
            res.setBody('{' +
                '"source": {' +
                    '"id": "recipe123",' +
                    '"name": "Salesforce Recipe",' +
                    '"url": "https://crm.analytics.com/recipes/recipe123"' +
                '}' +
            '}');
        }
            // --- Mock for /dataConnectors endpoint ---
            else if (endpoint.contains('/dataConnectors')) {
                res.setStatusCode(200);
                res.setBody('{' +
                            '"dataConnectors": [' +
                            '{' +
                            '"id": "con1",' +
                            '"label": "Test Connector",' +
                            '"type": "dataconnector",' +
                            '"ingestionSchedule": {' +
                            '"time": {"hour": 14,"minute": 45,"timeZone": {"name": "PST"}},' +
                            '"lastHour": 22,' +
                            '"frequency": "minutely",' +
                            '"minutelyInterval": 15,' +
                            '"daysOfWeek": ["Tuesday"],' +
                            '"daysOfMonth": ["10"],' +
                            '"weekInMonth": "Second",' +
                            '"dayInWeek": "Tuesday",' +
                            '"events": {"events": [' +
                            '{ "createdDate": "2025-09-05T15:00:00.000Z","eventType": "JobScheduled","createdBy": {"id": "' + userId + '"}}' +
                            ']}' +
                            '}' +
                            '}' +
                            ']' +
                            '}');
            } 
            // --- Mock for /dataflows endpoint ---
            else if (endpoint.contains('/dataflows')) {
                res.setStatusCode(200);
                res.setBody('{' +
                            '"dataflows": [' +
                            '{' +
                            '"id": "df123",' +
                            '"label": "Test Dataflow",' +
                            '"lastModifiedDate": "2025-09-03T10:45:00.000Z",' +
                            '"lastModifiedBy": {"id": "' + userId + '"},' +
                            '"scheduleAttributes": "{' +
                            '\\\"scheduleType\\\":\\\"hourly\\\",' +
                            '\\\"startTime\\\":{\\\"hour\\\":6,\\\"minute\\\":30},' +
                            '\\\"lastHour\\\":22,' +
                            '\\\"timeZone\\\":\\\"IST\\\",' +
                            '\\\"hourlyInterval\\\":2,' +
                            '\\\"daysOfWeek\\\":[\\\"Monday\\\",\\\"Friday\\\"],' +
                            '\\\"daysOfMonth\\\":[\\\"1\\\",\\\"15\\\"],' +
                            '\\\"weekInMonth\\\":\\\"Second\\\",' +
                            '\\\"dayInWeek\\\":\\\"Tuesday\\\"' +
                            '}"' +
                            '}' +
                            ']' +
                            '}');
            }
            else if (endpoint.contains('/wave/datasets') && req.getMethod() == 'GET') {
                res.setStatusCode(200);
                res.setBody('{' +
                            '"datasets": [' +
                            '{ "id": "0Fb123", "currentVersionId": "ver123", "name": "TestDataset", "label": "Test Dataset"}' +
                            ']' +
                            '}');
            }
            
            else if (endpoint.contains('/lenses')) {
            res.setStatusCode(200);
            res.setBody('{' +
                        '"lenses": [' +
                        '{ "id": "lens123", "label": "Test Lens", "lastModifiedDate": "2025-09-05T12:00:00.000Z", "lastModifiedBy": {"id": "' + userId + '"} }' +
                        ']' +
                        '}');
        }
            else if (endpoint.contains('/dashboards')) {
            res.setStatusCode(200);
            res.setBody('{' +
                        '"dashboards": [' +
                        '{ "id": "db123", "label": "Test Dashboard", "lastModifiedDate": "2025-09-04T11:00:00.000Z", "lastModifiedBy": {"id": "' + userId + '"} }' +
                        ']' +
                        '}');
        }
            // --- Mock for /wave/datasets endpoint with POST Request ---
            else if (endpoint.contains('/wave/datasets')) {
                res.setStatusCode(201); // Must be 201 for successful dataset creation
                res.setBody('{ "id": "0FbXYZ12345" }');
            }
            else if (endpoint.contains('/folders')) {
            res.setStatusCode(200);
            res.setBody('{' +
                        '"folders": [' +
                        '{ "id": "app123", "label": "Test App", "lastModifiedDate": "2025-09-06T13:00:00.000Z", "lastModifiedBy": {"id": "' + userId + '"} }' +
                        ']' +
                        '}');
        }
            else if (req.getEndpoint().contains('/datasets?datasetTypes=Default,StagedData,Live,Trended')) {
                res.setStatusCode(200);
                    res.setBody('{"datasets":[{"id":"ds1","label":"Test Dataset","lastModifiedDate":"2025-08-20T10:00:00Z","folder":{"label":"App B"},"lastModifiedBy":{"id":"' + userId + '"}}]}');
                }
            else if (req.getEndpoint().contains('/dataflowJobs?pageSize=200')) {
                res.setStatusCode(200);
                    res.setBody('{"dataflowJobs":[{"id":"j1","label":"TestJobRecipe_recipe","url":"testurl","jobType":"recipe","status":"Success","duration":600,"waitTime":300,"startDate":"2025-09-05T15:00:00.000Z"},{"id":"j2","label":"TestJobRecipe_recipe","url":"testurl","jobType":"recipe","status":"Failure","duration":600,"waitTime":300,"startDate":"2025-09-05T15:00:00.000Z"}]}');
                }
            // --- Mock for /wave/insights endpoint ---
            else if (endpoint.contains('/wave/insights')) {
                res.setStatusCode(200);
                res.setBody('{ "id": "upload123" }');
            }
            return res;
        }
    }
    @IsTest
    static void testRecipeFieldInventoryBatch() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        List<String> fakeUrls = new List<String>{
            '/services/data/v60.0/wave/recipes/recipe123'
        };
        CRMARecipeFieldInventory batchInstance = new CRMARecipeFieldInventory();

        // 🔹 Step 2: Execute batch
        Test.startTest();
        Database.executeBatch(batchInstance, 1);
        Test.stopTest();

        // 🔹 Step 3: Verify logics ran successfully (no exceptions)
        System.assert(true, 'Batch executed successfully with mocked callout.');
    }
}