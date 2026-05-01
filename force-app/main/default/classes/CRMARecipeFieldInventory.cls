/**
* @File Name : CRMARecipeFieldInventory.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : September 12, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 12, 2025 |   | Initial Version
**/

public class CRMARecipeFieldInventory implements Database.Batchable<String>, Database.AllowsCallouts, Database.Stateful {

    private List<String> recipeUrls;
    private Map<String, String> allRecipeData = new Map<String, String>(); // datasetName → recipeKey
    private static final String NC = 'callout:CRMA_SF_API';

    // --- BATCH START ---
    public Iterable<String> start(Database.BatchableContext BC) {
        recipeUrls = CRMAAssetService.getRecipeUrl();
        return (recipeUrls != null && !recipeUrls.isEmpty()) ? recipeUrls : new List<String>();
    }

    // --- BATCH EXECUTE ---
    public void execute(Database.BatchableContext BC, List<String> scope) {
        for (String recipeUrl : scope) {
            try {
                RecipeData recipeData = getRecipeData(recipeUrl);
                if (recipeData != null && recipeData.datasetNames != null && !recipeData.datasetNames.isEmpty()) {
                    String recipeKey = recipeData.recipeName + '|' + recipeData.recipeLabel;
                    for (String datasetName : recipeData.datasetNames) {
                        allRecipeData.put(datasetName, recipeKey);
                    }
                }
            } catch (Exception e) {
                System.debug(' Error processing recipe URL: ' + recipeUrl + ' - ' + e.getMessage());
            }
        }
    }

    // --- BATCH FINISH ---
    public void finish(Database.BatchableContext BC) {
        if (!allRecipeData.isEmpty()) {
            // Chain the update batch
            Database.executeBatch(new CRMAFieldInventoryUpdater(allRecipeData), 2000);
        }
        System.debug(' Recipe Field Inventory batch completed');
    }

    // --- SUPPORT METHODS ---

    private RecipeData getRecipeData(String endpoint) {
        if (String.isBlank(endpoint)) return null;

        Http http = new Http();
        HttpRequest req = new HttpRequest();
        // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + endpoint);
        req.setEndpoint(NC + endpoint);
        req.setMethod('GET');
        // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('Accept', 'application/json');

        HttpResponse res = http.send(req);
        if (res.getStatusCode() != 200) {
            System.debug(' Error fetching recipe ' + endpoint + ': ' + res.getBody());
            return null;
        }

        Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        System.debug('recipeDefinition result : '+result);
        Map<String, Object> recipeDefinition = (Map<String, Object>) result.get('recipeDefinition');
        System.debug('recipeDefinition : '+recipeDefinition);
        if (recipeDefinition == null) return null;

        RecipeData data = new RecipeData();
        data.recipeName  = (String) result.get('name');
        data.recipeLabel = (String) result.get('label');
        data.recipeId    = (String) result.get('id');
        data.datasetNames = parseRecipeNodes(recipeDefinition);
        return data;
    }

    private Set<String> parseRecipeNodes(Map<String, Object> recipe) {
        Map<String, Object> nodes = (Map<String, Object>) recipe.get('nodes');
        Set<String> outputDatasets = new Set<String>();
        if (nodes == null) return outputDatasets;

        for (String nodeKey : nodes.keySet()) {
            Map<String, Object> node = (Map<String, Object>) nodes.get(nodeKey);
            if ((String) node.get('action') == 'save') {
                Map<String, Object> params = (Map<String, Object>) node.get('parameters');
                if (params != null) {
                    Map<String, Object> dataset = (Map<String, Object>) params.get('dataset');
                    if (dataset != null && dataset.get('type') == 'analyticsDataset') {
                        outputDatasets.add((String) dataset.get('name'));
                    }
                }
            }
        }
        return outputDatasets;
    }

    private class RecipeData {
        String recipeName;
        String recipeLabel;
        String recipeId;
        Set<String> datasetNames;
    }
}