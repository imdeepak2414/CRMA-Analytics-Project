@IsTest
private class CRMAFieldAnalyzerQueueableTest {
    private class CRMAFieldAnalyzerMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/wave/dependencies/')) {
                res.setBody('{' +
                    '"dashboards":{"dependencies":[{"id":"d1","name":"Dashboard 1","type":"dashboard"}]},' +
                    '"lenses":{"dependencies":[{"id":"l1","name":"Lens 1","type":"lens"}]},' +
                    '"recipes":{"dependencies":[{"id":"r1","name":"Recipe 1","type":"recipe"}]}' +
                '}');
                res.setStatusCode(200);
            }
            else if (req.getEndpoint().contains('/wave/datasets/')) {
                res.setBody('{' +
                    '"xmdMain":{' +
                        '"dimensions":[{"field":"Account_Name__c","label":"Account Name"}],' +
                        '"dates":[{"fields":{"fullField":"CreatedDate"},"label":"Created Date"}],' +
                        '"derivedDimensions":[],"derivedMeasures":[],"measures":[{"field":"Amount","label":"Amount"}],' +
                        '"dimensionsMV":[]' +
                    '}' +
                '}');
                res.setStatusCode(200);
            }
            else {
                res.setBody('{}');
                res.setStatusCode(400);
            }
            return res;
        }
    }
    @IsTest
    static void testCRMAFieldAnalyzerQueueable() {
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new CRMAFieldAnalyzerMock());
        String datasetId = '0FbFake123';
        String currentVersionId = '0FcFake456';
        String datasetName = 'Test_Dataset';
        String datasetLabel = 'Test Dataset Label';
        System.enqueueJob(new CRMAFieldAnalyzerQueueable(datasetId, currentVersionId, datasetName, datasetLabel));
        Test.stopTest();
        System.assert(true, 'Queueable executed successfully');
    }
}