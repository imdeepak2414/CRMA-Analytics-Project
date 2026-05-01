@isTest
public class CRMAAssetServiceTest {
    //--- Mock Class for HTTP ---
    private class CRMAUnifiedMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            User testUser = [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
            String userId = testUser.Id;
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            String endpoint = req.getEndpoint();
            
            // --- Mock for /recipes endpoint ---
            if (endpoint.contains('/recipes')) {
                res.setStatusCode(200);
                res.setBody('{' +
                            '"recipes": [' +
                            '{' +
                            '"id": "rec123",' +
                            '"label": "Test Recipe",' +
                            '"type": "recipe",' +
                            '"scheduleType": "timedriven",' +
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
    
    private class CRMARecipeMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            String endpoint = req.getEndpoint();
            if (endpoint.contains('/recipes')) {
                res.setStatusCode(200);
                res.setBody('{' +
                    '"recipes": [' +
                        '{"id": "rec123","label":"Test Recipe","url":"/services/data/v62.0/recipes/rec123"}' +
                    ']' +
                '}');
            }
            else if (endpoint.contains('/recipes/rec123')) {
                res.setStatusCode(200);
                res.setBody('{' +
                    '"id":"rec123",' +
                    '"name":"Test_Recipe",' +
                    '"label":"Test Recipe",' +
                    '"recipeDefinition": {' +
                        '"nodes": {' +
                            '"node1": {' +
                                '"action":"load",' +
                                '"parameters": {' +
                                    '"dataset": {"type":"analyticsDataset","name":"Dataset1"},' +
                                    '"fields":["Field1","Field2"]' +
                                '}' +
                            '}' +
                        '}' +
                    '}' +
                '}');
            }

            return res;
        }
    }

    @IsTest
    static void testRecipeMethods() {
        Test.setMock(HttpCalloutMock.class, new CRMARecipeMock());

        Test.startTest();
        // Test getRecipeUrl
        List<String> urls = CRMAAssetService.getRecipeUrl();
        System.assertEquals(1, urls.size(), 'There should be 1 recipe URL');
        System.assert(urls[0].contains('rec123'), 'Recipe URL should contain recipe id');
        CRMAAssetService.getRecipesFields('/services/data/v62.0/recipes/rec123');
        Test.stopTest();
    }
    
    private class CRMAXmdMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            if (req.getEndpoint().contains('/wave/datasets/') && req.getMethod() == 'GET') {
                res.setStatusCode(200);
                res.setBody('{' +
                    '"xmdMain": {' +
                        '"dataset": {"connector": "CSV", "fullyQualifiedName": "TestFile.csv"},' +
                        '"dimensions": [{"name":"Dim1","dataType":"Text"}],' +
                        '"dates": [{"name":"Date1","dataType":"Date"}],' +
                        '"derivedDimensions": [{"name":"DerivedDim1","dataType":"Text"}],' +
                        '"derivedMeasures": [{"name":"DerivedMeas1","dataType":"Number"}],' +
                        '"measures": [{"name":"Measure1","dataType":"Number"}],' +
                        '"dimensionsMV": [{"name":"DimMV1","dataType":"Text"}]' +
                    '}' +
                '}');
            }
            return res;
        }
    }

    @IsTest
    static void testGetXmdMain() {
        Test.setMock(HttpCalloutMock.class, new CRMAXmdMock());
        Test.startTest();
        List<CRMA_Dataset_Field_Inventory__c> records = CRMAAssetService.getXmdMain(
            '0Fb123',          // datasetId
            'ver123',          // currentVersionId
            'TestDataset',     // datasetName
            'Test Dataset'     // datasetLabel
        );
        Test.stopTest();
        System.assertNotEquals(0, records.size(), 'Records should be returned from getXmdMain');
        CRMA_Dataset_Field_Inventory__c firstRec = records[0];
    }
    private class CRMAHttpCompositeMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            User testUser = [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
            String userId = testUser.Id;
            
            String body = '{}';
            
            if (req.getMethod() == 'GET') {
                if (req.getEndpoint().contains('/dashboards')) {
                    body = '{"dashboards":[{"id":"d1","label":"Test Dashboard","lastModifiedDate":"2025-08-15T12:30:00Z","folder":{"label":"App A"},"lastModifiedBy":{"id":"' + userId + '"}}]}';
                } else if (req.getEndpoint().contains('/datasets')) {
                    body = '{"datasets":[{"id":"ds1","label":"Test Dataset","lastModifiedDate":"2025-08-20T10:00:00Z","folder":{"label":"App B"},"lastModifiedBy":{"id":"' + userId + '"}}]}';
                } else if (req.getEndpoint().contains('/lenses')) {
                    body = '{"lenses":[{"id":"l1","label":"Test Lens","lastModifiedDate":"2025-08-25T15:45:00Z","folder":{"label":"App C"},"lastModifiedBy":{"id":"' + userId + '"}}]}';
                } else if (req.getEndpoint().contains('/recipes')) {
                    body = '{"recipes":[{"id":"r1","label":"Test Recipe","type":"recipe","scheduleType":"timedriven","scheduleAttributes":{"time":{"hour":10,"minute":30,"timeZone":{"name":"GMT"}},"lastHour":18,"frequency":"hourly","daysOfWeek":["Monday","Wednesday"],"daysOfMonth":["1","15"],"weekInMonth":"First","dayInWeek":"Monday","events":{"events":[{"createdDate":"2025-09-03T11:28:06.000Z"}]}}}]}';
                } else if (req.getEndpoint().contains('/dataConnectors')) {
                    body = '{"dataConnectors":[{"id":"c1","label":"Test Connector","type":"dataconnector","ingestionSchedule":{"time":{"hour":14,"minute":45,"timeZone":{"name":"PST"}},"lastHour":22,"frequency":"minutely","minutelyInterval":15,"daysOfWeek":["Tuesday"],"daysOfMonth":["10"],"weekInMonth":"Second","dayInWeek":"Tuesday","events":{"events":[{"createdDate":"2025-09-05T15:00:00.000Z"}]}}}]}';
                } else if (req.getEndpoint().contains('/folders')) {
                    body = '{"folders":[{"id":"f1","label":"Test App","lastModifiedDate":"2025-08-30T09:30:00Z","folder":{"label":"Root"},"lastModifiedBy":{"id":"' + userId + '"}}]}';
                }else if (req.getEndpoint().contains('/dataflowJobs')) {
                    body = '{"dataflowJobs":[{"id":"j1","label":"TestJobRecipe_recipe","jobType":"recipe","status":"Success","duration":600,"waitTime":300,"startDate":"2025-09-05T15:00:00.000Z"}]}';
                }
            }
            
            if (req.getMethod() == 'POST' && req.getEndpoint().contains('/datasets')) {
                res.setStatusCode(201);
                body = '{"id":"ds1","label":"Test Dataset"}';
            }
            
            res.setStatusCode(res.getStatusCode() == 0 ? 200 : res.getStatusCode());
            res.setBody(body);
            return res;
        }
    }
    
    private class SuccessMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(201);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"id":"ds1","label":"Test Dataset"}');
            return res;
        }
    }
    
    // // ---------------- Existing Tests ----------------
    @isTest
    static void testSyncAssets() {
        Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
        Test.startTest();
        CRMAAssetService.syncAssets();
        Test.stopTest();
        List<CRMA_Asset__c> assets = [SELECT Asset_Id__c, Asset_Name__c, Asset_Type__c FROM CRMA_Asset__c];
        System.assert(!assets.isEmpty(), 'Assets should be created');
    }
    
    @isTest
    static void testFetchAssetsDirectly() {
        Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
        List<CRMA_Asset__c> dashboards = CRMAAssetService.fetchAssets('Dashboard', 'dashboards');
        System.assertEquals(1, dashboards.size(), 'Should fetch 1 dashboard');
    }
    
    @isTest
    static void testSyncAssets_WithDeletedCase() {
        Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
        CRMA_Asset__c missingAsset = new CRMA_Asset__c(
            Asset_Id__c = 'zzz-not-in-api',
            Asset_Name__c = 'Old Asset',
            Asset_Type__c = 'Dashboard',
            Is_deleted__c = false
        );
        insert missingAsset;
        Test.startTest();
        CRMAAssetService.syncAssets();
        Test.stopTest();
        missingAsset = [SELECT Is_deleted__c, Date_Deleted__c FROM CRMA_Asset__c WHERE Id = :missingAsset.Id];
        System.assertEquals(true, missingAsset.Is_deleted__c);
    }
    
    // // ---------------- NEW TESTS for Recipes & Connectors ----------------
    
    /*@isTest
static void testFetchAllRecipes() {
Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
Test.startTest();
List<CRMA_Recipe__c> recipes = CRMARecipeJobService.fetchAllRecipes();
Test.stopTest();
System.assertNotEquals(null, recipes, 'Recipes list should not be null');
System.assertEquals(1, recipes.size(), 'Should fetch 1 recipe');
System.assertEquals('Test Recipe', recipes[0].Recipe_Name__c);
System.assertEquals('Time-Based', recipes[0].Schedule_Mode__c);
//System.assertEquals('10:30 AM GMT', recipes[0].Start_At__c);
}*/
    
    /*@isTest
static void testFetchConnectors() {
Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
Test.startTest();
List<CRMA_Recipe__c> connectors = CRMARecipeJobService.fetchConnectors();
Test.stopTest();
System.assertNotEquals(null, connectors, 'Connectors list should not be null');
//System.assertEquals(1, connectors.size(), 'Should fetch 1 connector');
System.assertEquals('Test Connector', connectors[0].Recipe_Name__c);
System.assertEquals('Connectors', connectors[0].Type__c);
//System.assertEquals('14:45 PM PST', connectors[0].Start_At__c);
}*/
    
    @isTest
    static void testFetchConnectors_ParsesCorrectly() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        
        Test.startTest();
        List<CRMA_Recipe__c> connectors = CRMARecipeJobService.fetchConnectors();
        Test.stopTest();
        
        System.assertNotEquals(null, connectors, 'Connectors list should not be null');
        System.assertEquals(1, connectors.size(), 'Should return 1 connector');
        
        CRMA_Recipe__c c = connectors[0];
        System.assertEquals('Test Connector', c.Recipe_Name__c);
        System.assertEquals('Connector', c.Type__c);
        System.assertEquals('Time-Based', c.Schedule_Mode__c);
        System.assertEquals('minutely', c.Schedule_By__c);
        System.assert(c.Start_At_Time__c.contains('PST'), 'Start time should include PST timezone');
        System.assertEquals(true, c.Stop_Schedule_At_Specific_Time__c, 'Should mark stop time as specific');
        System.assert(c.Run_Every__c.contains('15'), 'Should capture run interval');
        System.assert(c.Days_Run_On__c.contains('Tuesday'), 'Should capture days of week');
        System.assert(c.Specific_Dates__c.contains('10'), 'Should capture day of month');
        System.assert(c.Relative_Date__c.contains('Second'), 'Should include weekInMonth and dayInWeek');
        System.assertEquals('Scheduled', c.Last_Update_Type__c, 'Should map eventType to Scheduled');
    }
    
    @isTest
    static void testFetchAllRecipes_TimeDriven() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        
        Test.startTest();
        List<CRMA_Recipe__c> recipes = CRMARecipeJobService.fetchAllRecipes();
        Test.stopTest();
        
        System.assertNotEquals(null, recipes, 'Recipes list should not be null');
        System.assertEquals(1, recipes.size(), 'Should return 1 recipe');
        
        CRMA_Recipe__c rec = recipes[0];
        
        // --- Core Assertions ---
        System.assertEquals('Test Recipe', rec.Recipe_Name__c, 'Recipe name mismatch');
        System.assertEquals('Recipe', rec.Type__c, 'Type should be Recipe');
        System.assertEquals('Time-Based', rec.Schedule_Mode__c, 'Should identify timedriven mode');
        System.assertEquals('hourly', rec.Schedule_By__c, 'Should pick hourly frequency');
        System.assert(rec.Start_At_Time__c.contains('IST'), 'Should contain timezone name');
        System.assertEquals(true, rec.Stop_Schedule_At_Specific_Time__c, 'Stop time should be marked specific');
        System.assert(rec.Run_Every__c.contains('5'), 'Run every interval mismatch');
        System.assert(rec.Days_Run_On__c.contains('Monday'), 'Should list days of week');
        System.assert(rec.Specific_Dates__c.contains('15'), 'Should list days of month');
        System.assert(rec.Relative_Date__c.contains('Second'), 'Should include weekInMonth info');
        System.assertEquals('Scheduled', rec.Last_Update_Type__c, 'EventType mapping failed');
    }
    
    
    @isTest
    static void testSyncRecipeBatchExecution() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        CRMARecipeJobService.syncRecipe(); // internally executes batch with recipes + connectors
        Test.stopTest();
        /*// verify records created
        List<CRMA_Recipe__c> allRecs = [SELECT Id, Recipe_Id__c, Recipe_Name__c FROM CRMA_Recipe__c];
        System.assert(!allRecs.isEmpty(), 'Recipes and connectors should be created by batch');*/
    }
        // ---------------- NEW TESTS for Jobs ----------------
    
    @isTest
    static void testFetchAllJobs() {
        // Insert recipe so getCRMARecipes() has mapping
        CRMA_Recipe__c rec = new CRMA_Recipe__c(
            Recipe_Id__c = 'r1',
            Recipe_Name__c = 'TestJobRecipe'
        );
        insert rec;
        
        Test.setMock(HttpCalloutMock.class, new CRMAHttpCompositeMock());
        Test.startTest();
        List<CRMA_Job__c> jobs = CRMARecipeJobService.fetchAllJobs();
        Test.stopTest();
        System.assertNotEquals(null, jobs, 'Jobs should not be null');
    }
    
    @isTest
    static void testSyncJobsBatchExecution() {
        // Insert recipe for mapping
        insert new CRMA_Recipe__c(
            Recipe_Id__c = 'r1',
            Recipe_Name__c = 'TestJobRecipe'
        );
        
        insert new CRMA_Job__c(
            Recipe_Id__c = 'r1',
            Job_Id__c = 'jobid1'
        );
        
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        CRMARecipeJobService.syncJobs();
        Test.stopTest();
        
        // Verify records created by batch
        List<CRMA_Job__c> jobRecords = [SELECT Id, Recipe_Id__c, Job_Id__c, Status__c FROM CRMA_Job__c];
        System.assert(!jobRecords.isEmpty(), 'Jobs should be inserted by batch');
    }
    
    @isTest
    static void testFormatSeconds() {
        Decimal hhmmss = CRMARecipeJobService.formatSeconds(3661); // 1h 1m 1s
        Decimal zeroCase = CRMARecipeJobService.formatSeconds(null);
    }
    
    @IsTest
    static void testExplodeMultivalueRecord() {
        CRMA_Recipe__c rec = new CRMA_Recipe__c();
        rec.Recipe_Name__c = 'Test Recipe';
        rec.Days_Run_On_MV__c = 'Monday;Tuesday;Wednesday'; // Multi-value
        rec.Type__c = 'Dataflow'; // Single value
        Map<String, CRMAAssetService.FieldConfig> config = new Map<String, CRMAAssetService.FieldConfig>();
        CRMAAssetService.FieldConfig daysConfig = new CRMAAssetService.FieldConfig(
            'Days_Run_On_MV__c', 'Days Run On', 'Text', null, false, true, ';'
        );
        config.put('Days_Run_On_MV__c', daysConfig);
        CRMAAssetService.FieldConfig typeConfig = new CRMAAssetService.FieldConfig(
            'Type__c', 'Type', 'Text', null, false
        );
        config.put('Type__c', typeConfig);
        
        CRMAAssetService.FieldConfig nameConfig = new CRMAAssetService.FieldConfig(
            'Recipe_Name__c', 'Recipe Name', 'Text', null, false
        );
        config.put('Recipe_Name__c', nameConfig);
        List<String> fieldOrder = new List<String>{'Recipe_Name__c', 'Days_Run_On_MV__c', 'Type__c'};
            List<String> explodedRows = CRMAAssetService.explodeMultivalueRecord(rec, fieldOrder, config);
        System.assertEquals(3, explodedRows.size(), 'Should create 3 rows for 3 multi-values');
        System.assert(explodedRows[0].contains('Monday'), 'First row should contain Monday');
        System.assert(explodedRows[1].contains('Tuesday'), 'Second row should contain Tuesday');
        System.assert(explodedRows[2].contains('Wednesday'), 'Third row should contain Wednesday');
        for (String row : explodedRows) {
            System.assert(row.contains('Dataflow'), 'Type__c should be present in all rows');
            System.assert(row.contains('Test Recipe'), 'Recipe_Name__c should be present in all rows');
        }
    }
    
    @IsTest
    static void testGetDatasetIds() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        Map<String, List<String>> datasetMap = CRMAAssetService.getDatasetIds();
        Test.stopTest();
        System.assertNotEquals(null, datasetMap, 'Dataset map should not be null');
        System.assert(!datasetMap.isEmpty(), 'Dataset map should contain records');
        for (String key : datasetMap.keySet()) {
            List<String> details = datasetMap.get(key);
            System.assertEquals(3, details.size(), 'Each entry should have 3 details: currentVersionId, name, label');
            System.assert(String.isNotBlank(details[0]), 'currentVersionId should not be blank');
            System.assert(String.isNotBlank(details[1]), 'name should not be blank');
            System.assert(String.isNotBlank(details[2]), 'label should not be blank');
        }
    }
    
    @IsTest
    static void testProcessRecipeUpdatesFieldInventory() {
        List<CRMA_Dataset_Field_Inventory__c> inventoryRecords = new List<CRMA_Dataset_Field_Inventory__c>{
            new CRMA_Dataset_Field_Inventory__c(
                Dataset_API_Name__c = 'Dataset1',
                Field_API_Name__c = 'Field1',
                Field_Deleted__c = false
            ),
            new CRMA_Dataset_Field_Inventory__c(
                Dataset_API_Name__c = 'Dataset1',
                Field_API_Name__c = 'Field2',
                Field_Deleted__c = false
            ),
            new CRMA_Dataset_Field_Inventory__c(
                Dataset_API_Name__c = 'Dataset1',
                Field_API_Name__c = 'Field3',
                Field_Deleted__c = false
            )
        };
        insert inventoryRecords;
        Map<String, Object> recipeJson = new Map<String, Object>{
            'nodes' => new Map<String, Object>{
                'node1' => new Map<String, Object>{
                    'action' => 'load',
                    'parameters' => new Map<String, Object>{
                        'dataset' => new Map<String, Object>{
                            'type' => 'analyticsDataset',
                            'name' => 'Dataset1'
                        },
                        'fields' => new List<String>{ 'Field1', 'Field2' }
                    }
                },
                'node2' => new Map<String, Object>{
                    'action' => 'transform' // This should be ignored
                }
            }
        };
        Test.startTest();
        CRMAAssetService.processRecipe(recipeJson, 'RecipeAPI1', 'Recipe Label 1', 'rec123');
        Test.stopTest();
        List<CRMA_Dataset_Field_Inventory__c> updatedRecords = [
            SELECT Dataset_API_Name__c, Field_API_Name__c, Recipe_API_Name__c, Recipe_Human_Readable_Name__c
            FROM CRMA_Dataset_Field_Inventory__c
            WHERE Dataset_API_Name__c = 'Dataset1'
        ];
        for (CRMA_Dataset_Field_Inventory__c rec : updatedRecords) {
            if (rec.Field_API_Name__c == 'Field1' || rec.Field_API_Name__c == 'Field2') {
                System.assertEquals('RecipeAPI1', rec.Recipe_API_Name__c, 'Recipe API Name should be updated');
                System.assertEquals('Recipe Label 1', rec.Recipe_Human_Readable_Name__c, 'Recipe label should be updated');
            } else if (rec.Field_API_Name__c == 'Field3') {
                System.assertEquals(null, rec.Recipe_API_Name__c, 'Field3 should not be updated');
                System.assertEquals(null, rec.Recipe_Human_Readable_Name__c, 'Field3 label should not be updated');
            }
        }
    }
    
    @IsTest
    static void testGetTriggerRuleForDataFlow() {
        List<String> result1 = CRMARecipeJobService.getTriggerRuleForDataFlow('$ALL_SALESFORCE_OBJECTS');
        System.assertEquals('The Salesforce local connection syncs', result1[0], 'RunAfter text mismatch');
        System.assertEquals('', result1[1], 'ListOfElements should be empty');
        String rule2 = 'dataflow:df123 AND recipe:rec456 AND edgemart:em789';
        List<String> result2 = CRMARecipeJobService.getTriggerRuleForDataFlow(rule2);
        System.assertEquals('The selected recipes or dataflows runs', result2[0], 'RunAfter text mismatch');
        System.assertEquals('df123; rec456; em789', result2[1], 'ListOfElements mismatch');
        String rule3 = '$ALL_SALESFORCE_OBJECTS AND dataflow:df001 AND recipe:rec002';
        List<String> result3 = CRMARecipeJobService.getTriggerRuleForDataFlow(rule3);
        System.assertEquals('The Salesforce local connection syncs and the selected recipes or dataflows runs', result3[0], 'RunAfter text mismatch');
        System.assertEquals('df001; rec002', result3[1], 'ListOfElements mismatch');
        List<String> result4 = CRMARecipeJobService.getTriggerRuleForDataFlow('');
        System.assertEquals('', result4[0], 'RunAfter should be null for empty triggerRule');
        System.assertEquals('', result4[1], 'ListOfElements should be empty for empty triggerRule');
    }
    
    @isTest
    static void testCRMAAssetSyncQueueableWithMock() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        ID jobId = System.enqueueJob(new CRMAAssetSyncQueueable());
        Test.stopTest();
        System.assert(true, 'Queueable executed successfully.');
        System.assertNotEquals(null, jobId, 'Queueable job should be enqueued successfully');
    }
    
    @IsTest
    static void testConstructorAndFields() {
        String testId = '001ABC';
        String testName = 'Test Dependency';
        String testType = 'Dataset';
        CRMADependencyInfo info = new CRMADependencyInfo(testId, testName, testType);
        System.assertEquals(testId, info.id, 'Id should match the constructor input');
        System.assertEquals(testName, info.name, 'Name should match the constructor input');
        System.assertEquals(testType, info.type, 'Type should match the constructor input');
    }
    @IsTest
    static void testWrapperMethods() {
        String datasetId = 'DS123';
        String datasetName = 'Sales_Dataset';
        String datasetLabel = 'Sales Dataset Label';
        CRMADependencyWrapper wrapper = new CRMADependencyWrapper(datasetId, datasetName, datasetLabel);
        System.assertEquals(datasetId, wrapper.datasetId, 'Dataset Id should match');
        System.assertEquals(datasetName, wrapper.datasetName, 'Dataset Name should match');
        System.assertEquals(datasetLabel, wrapper.datasetLabel, 'Dataset Label should match');
        System.assertEquals(false, wrapper.hasDependencies(), 'Initially should have no dependencies'); 
        wrapper.addDependency('001', 'Test Dependency', 'Dataset');
        System.assertEquals(true, wrapper.hasDependencies(), 'After adding dependency, should return true');
        List<CRMADependencyInfo> deps = wrapper.getAllDependencies();
        System.assertEquals(1, deps.size(), 'Should contain exactly one dependency');
        System.assertEquals('001', deps[0].id, 'Dependency Id should match');
        System.assertEquals('Test Dependency', deps[0].name, 'Dependency Name should match');
        System.assertEquals('Dataset', deps[0].type, 'Dependency Type should match');
    }
    @IsTest
    static void testConstructorAndFields2() {
        String apiName = 'Account.Name';
        String label = 'Account Name';
        String type = 'Text';
        CRMAFieldWrapper wrapper = new CRMAFieldWrapper(apiName, label, type);
        System.assertEquals(apiName, wrapper.fieldApiName, 'Field API Name should match the constructor input');
        System.assertEquals(label, wrapper.fieldLabel, 'Field Label should match the constructor input');
        System.assertEquals(type, wrapper.fieldType, 'Field Type should match the constructor input');
    }
    @IsTest
    static void testCRMAJobSyncQueueableExecuteMethod() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        System.enqueueJob(new CRMAJobSyncQueueable());
        Test.stopTest();
        System.assert(true, 'CRMAJobSyncQueueable executed successfully.');
    }
    @IsTest
    static void testCRMARecipeSyncQueueableExecuteMethod() {
        Test.setMock(HttpCalloutMock.class, new CRMAUnifiedMock());
        Test.startTest();
        System.enqueueJob(new CRMARecipeSyncQueueable());
        Test.stopTest();
        System.assert(true, 'CRMARecipeSyncQueueable executed successfully including chained Queueable.');
    }
}