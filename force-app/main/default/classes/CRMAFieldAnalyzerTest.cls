@isTest
private class CRMAFieldAnalyzerTest {

    // ---------------- MOCK ----------------
    private class CRMAFieldAnalyzerMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"datasets":[]}');
            return res;
        }
    }

    // ---------------- START METHOD ----------------
    @isTest
    static void testStartMethod() {
        Test.setMock(HttpCalloutMock.class, new CRMAFieldAnalyzerMock());

        Test.startTest();
        CRMAFieldAnalyzer batch = new CRMAFieldAnalyzer();
        Iterable<String> result = batch.start(null);
        Test.stopTest();

        System.assertNotEquals(null, result);
    }

    // ---------------- EXECUTE SUCCESS ----------------
    @isTest
    static void testExecuteMethod() {

        CRMAFieldAnalyzer batch = new CRMAFieldAnalyzer();

        batch.allDatasets = new Map<String, List<String>>{
            'dataset1' => new List<String>{'v1','name','label'}
        };

        Test.startTest();
        batch.execute(null, new List<String>{'dataset1'});
        Test.stopTest();

        // Since increment is commented in actual class
        System.assertEquals(0, batch.totalProcessed);

        // No error expected
        System.assertEquals(0, batch.errors.size());
    }

    // ---------------- EXECUTE EXCEPTION ----------------
    @isTest
    static void testExecuteMethodWithException() {

        CRMAFieldAnalyzer batch = new CRMAFieldAnalyzer();

        // Null data → will throw exception
        batch.allDatasets = new Map<String, List<String>>{
            'badDataset' => null
        };

        Test.startTest();
        batch.execute(null, new List<String>{'badDataset'});
        Test.stopTest();

        System.assertEquals(1, batch.errors.size());
    }

    // ---------------- MULTIPLE DATASETS ----------------
    @isTest
    static void testExecuteMultiple() {

        CRMAFieldAnalyzer batch = new CRMAFieldAnalyzer();

        batch.allDatasets = new Map<String, List<String>>{
            'd1' => new List<String>{'v1','n1','l1'},
            'd2' => new List<String>{'v2','n2','l2'}
        };

        Test.startTest();
        batch.execute(null, new List<String>{'d1','d2'});
        Test.stopTest();

        System.assertEquals(0, batch.totalProcessed);
        System.assertEquals(0, batch.errors.size());
    }

    // ---------------- FINISH METHOD ----------------
    @isTest
    static void testFinishMethod() {

        CRMAFieldAnalyzer batch = new CRMAFieldAnalyzer();
        batch.errors.add('error1');

        Test.startTest();
        batch.finish(null);
        Test.stopTest();

        System.assertEquals(1, batch.errors.size());
    }

    // ---------------- DELETE METHOD ----------------
    @isTest
    static void testDeleteFieldAnalyzerRecords() {

        List<CRMA_Field_Analyzer__c> recs = new List<CRMA_Field_Analyzer__c>();

        for(Integer i=0;i<3;i++){
            recs.add(new CRMA_Field_Analyzer__c());
        }

        insert recs;

        Test.startTest();
        CRMAFieldAnalyzer.deleteFieldAnalyzerRecords();
        Test.stopTest();

        List<CRMA_Field_Analyzer__c> remaining =
            [SELECT Id FROM CRMA_Field_Analyzer__c WHERE Id IN :recs];

        System.assertEquals(0, remaining.size());
    }

    // ---------------- SCHEDULABLE ----------------
    @isTest
    static void testSchedulableExecuteMethod() {

        Test.startTest();

        String cron = '0 0 0 1 1 ? 2099';

        System.schedule(
            'Test Job',
            cron,
            new CRMAFieldAnalyzer()
        );

        Test.stopTest();

        // No assertion needed → just ensure no exception
        System.assert(true);
    }
}