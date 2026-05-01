@IsTest
public class CRMADatasetUnifiedMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
        HttpResponse res = new HttpResponse();
        res.setHeader('Content-Type', 'application/json');
        String endpoint = req.getEndpoint();
        String method = req.getMethod();
        String jsonResponse;

        // Case 1: Create Dataset (POST /wave/datasets)
        if (method == 'POST' && endpoint.contains('/services/data/') && endpoint.contains('/wave/datasets')) {
            System.assertEquals('POST', method, 'Expected POST method for dataset creation');
            jsonResponse = '{"id": "0Fbxx0000000001AAA", "name": "TestDataset", "label": "Test Dataset"}';
            res.setBody(jsonResponse);
            res.setStatusCode(201);
            return res;
        }

        // Case 2: Dataset list API
        else if (method == 'GET' && endpoint.contains('datasets?datasetTypes')) {
            jsonResponse = '{"datasets":[' +
                '{"id":"ds1","currentVersionId":"v1","label":"Sales Dataset","name":"Sales_Data"},' +
                '{"id":"ds2","currentVersionId":"v2","label":"Marketing Dataset","name":"Marketing_Data"},' +
                '{"id":"ds3","currentVersionId":"v3","label":"Finance Dataset","name":"Finance_Data"}' +
            ']}';
            res.setBody(jsonResponse);
            res.setStatusCode(200);
            return res;
        }

        // Case 3: Specific dataset version (XMD API)
        else if (method == 'GET' && endpoint.contains('/versions/')) {
            jsonResponse = '{' +
                '"xmdMain": {' +
                    '"dataset": {' +
                        '"connector": "CSV",' +
                        '"fullyQualifiedName": "Sales_Data.csv"' +
                    '},' +
                    '"dimensions": [' +
                        '{ "name": "Region", "label": "Region", "type": "Text" },' +
                        '{ "name": "Product", "label": "Product", "type": "Text" }' +
                    '],' +
                    '"dates": [' +
                        '{ "name": "CloseDate", "label": "Close Date", "type": "Date" }' +
                    '],' +
                    '"derivedDimensions": [' +
                        '{ "name": "DerivedRegion", "label": "Derived Region", "type": "Text" }' +
                    '],' +
                    '"derivedMeasures": [' +
                        '{ "name": "ProfitMargin", "label": "Profit Margin", "type": "Numeric" }' +
                    '],' +
                    '"measures": [' +
                        '{ "name": "Revenue", "label": "Revenue", "type": "Numeric" }' +
                    '],' +
                    '"dimensionsMV": [' +
                        '{ "name": "Region_MV", "label": "Region MV", "type": "Text" }' +
                    ']' +
                '}' +
            '}';
            res.setBody(jsonResponse);
            res.setStatusCode(200);
            return res;
        }

        // Default: Unknown endpoint
        else {
            jsonResponse = '{"message": "Unknown endpoint or unsupported method"}';
            res.setBody(jsonResponse);
            res.setStatusCode(404);
            return res;
        }
    }
}