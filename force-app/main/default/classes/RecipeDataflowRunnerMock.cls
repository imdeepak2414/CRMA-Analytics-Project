@isTest
global class RecipeDataflowRunnerMock implements HttpCalloutMock {

    global HTTPResponse respond(HTTPRequest req) {

        HttpResponse res = new HttpResponse();
        res.setHeader('Content-Type', 'application/json');

        String endpoint = req.getEndpoint();

        // Fetch Recipes API
        if(endpoint.contains('/wave/recipes')) {

            res.setStatusCode(200);
            res.setBody('{"recipes":[{"id":"recipe123","targetDataflowId":"dataflow123"}]}');

        }
        // Fetch Dataset API
        else if(endpoint.contains('/wave/datasets')) {

            res.setStatusCode(200);
            res.setBody('{"id":"dataset123"}');

        }
        // Schedule Recipe API
        else if(endpoint.contains('/schedule')) {

            res.setStatusCode(204);
            res.setBody('');

        }
        // Run Dataflow Job API
        else if(endpoint.contains('/wave/dataflowjobs')) {

            res.setStatusCode(201);
            res.setBody('{"jobId":"job123"}');

        }
        else {
            res.setStatusCode(200);
            res.setBody('{}');
        }

        return res;
    }
}