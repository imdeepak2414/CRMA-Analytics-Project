global class RecipeDataflowRunner implements Queueable, Database.AllowsCallouts {
    
    // Constants for recipe names
    private static final String RECIPES_KYNI = 'Recipes (Kyni)';
    private static final String FIELD_INVENTORY_KYNI = 'Field Inventory (Kyni)';
    private static final String JOBS_KYNI = 'Jobs (Kyni)';
    private static final String USAGE_ADOPTION_KYNI = 'Usage Adoption Enrichment (Kyni)';
    
    // API version
    private static final String API_VERSION = 'v62.0';
    private static final String NC = 'callout:CRMA_SF_API';
    
    // Cache for dataset IDs to avoid redundant API calls
    private static Map<String, String> datasetIdCache = new Map<String, String>();

    global void execute(QueueableContext context) {
        executeRecipeDataflows();
    }
    
    /**
     * Main method to fetch recipes, trigger dataflow jobs, and set up schedules
     * IMPORTANT: This runs recipes FIRST, then schedules them for future runs
     */
    global static void executeRecipeDataflows() {
        List<String> recipeNames = new List<String>{
            RECIPES_KYNI,
            FIELD_INVENTORY_KYNI,
            JOBS_KYNI,
            USAGE_ADOPTION_KYNI
        };
        
        Map<String, RecipeInfo> recipeInfoMap = new Map<String, RecipeInfo>();
        
        // Fetch recipe information (both targetDataflowId and recipeId)
        for(String recipeName : recipeNames) {
            RecipeInfo info = fetchRecipeInfo(recipeName);
            if(info != null) {
                recipeInfoMap.put(recipeName, info);
            } else {
                System.debug('Warning: No recipe info found for: ' + recipeName);
            }
        }
        
        // Run dataflow jobs
        if(!recipeInfoMap.isEmpty()) {
            
    
            // FIRST: Schedule recipes for future runs
            scheduleAllRecipes(recipeInfoMap);
            
           
            
            // SECOND: Run all recipes immediately
            runDataflowJobs(recipeInfoMap);
            
            
        } else {
            System.debug('No recipe information found to execute.');
        }
    }
    
    /**
     * Fetch dataset ID by dataset API name
     */
    public static String getDatasetId(String datasetApiName) {
        // Check cache first
        if(datasetIdCache.containsKey(datasetApiName)) {
            System.debug('Returning cached dataset ID for: ' + datasetApiName);
            return datasetIdCache.get(datasetApiName);
        }
        
        try {
            // Build endpoint URL
            // String endpoint = getBaseUrl() + '/services/data/' + API_VERSION + '/wave/datasets/' + datasetApiName;
            String endpoint = NC + '/services/data/' + API_VERSION + '/wave/datasets/CrmaAnalytics__' + datasetApiName;
            
            // Create HTTP request
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);
            
            // Send request
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if(res.getStatusCode() == 200) {
                // Parse response
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                String datasetId = (String) responseMap.get('id');
                
                if(String.isNotBlank(datasetId)) {
                    System.debug('Found dataset ID for ' + datasetApiName + ': ' + datasetId);
                    // Cache the result
                    datasetIdCache.put(datasetApiName, datasetId);
                    return datasetId;
                } else {
                    System.debug('Dataset ID not found in response for: ' + datasetApiName);
                }
            } else {
                System.debug('Error fetching dataset: ' + datasetApiName);
                System.debug('Status: ' + res.getStatusCode());
                System.debug('Body: ' + res.getBody());
            }
        } catch(Exception e) {
            System.debug('Exception in getDatasetId for ' + datasetApiName + ': ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
        }
        
        return null;
    }
    
    /**
     * Fetch multiple dataset IDs at once
     */
    public static Map<String, String> getDatasetIds(List<String> datasetApiNames) {
        Map<String, String> datasetIdMap = new Map<String, String>();
        
        for(String datasetApiName : datasetApiNames) {
            String datasetId = getDatasetId(datasetApiName);
            if(String.isNotBlank(datasetId)) {
                datasetIdMap.put(datasetApiName, datasetId);
            }
        }
        
        return datasetIdMap;
    }
    
    /**
     * Build trigger rule string from dataset API names
     */
    private static String buildTriggerRule(List<String> datasetApiNames) {
        List<String> triggerParts = new List<String>();
        
        for(String datasetApiName : datasetApiNames) {
            String datasetId = getDatasetId(datasetApiName);
            if(String.isNotBlank(datasetId)) {
                triggerParts.add('edgemart:' + datasetId);
            } else {
                System.debug('Warning: Could not find dataset ID for: ' + datasetApiName);
            }
        }
        
        if(triggerParts.isEmpty()) {
            System.debug('Error: No valid dataset IDs found for trigger rule');
            return null;
        }
        
        return String.join(triggerParts, ' AND ');
    }
    
    /**
     * Schedule all recipes based on their requirements
     */
    public static void scheduleAllRecipes(Map<String, RecipeInfo> recipeInfoMap) {
        System.debug('Starting recipe scheduling...');
        
        for(String recipeName : recipeInfoMap.keySet()) {
            RecipeInfo info = recipeInfoMap.get(recipeName);
            
            if(recipeName == FIELD_INVENTORY_KYNI) {
                scheduleFieldInventoryRecipe(info.recipeId);
            } else if(recipeName == JOBS_KYNI) {
                scheduleJobsRecipe(info.recipeId);
            } else if(recipeName == RECIPES_KYNI) {
                scheduleRecipesRecipe(info.recipeId);
            } else if(recipeName == USAGE_ADOPTION_KYNI) {
                checkAndScheduleUsageAdoption(info.recipeId);
                // scheduleUsageAdoptionRecipe(info.recipeId);
            }
        }
        
        System.debug('Recipe scheduling completed.');
    }
    
    /**
     * Schedule Field Inventory (Kyni) - Event-based
     */
    private static void scheduleFieldInventoryRecipe(String recipeId) {
        // Define dataset API names
        List<String> datasetApiNames = new List<String>{
            'Field_Analytics_Kyni_API',
            'Field_Inventory_Kyni_API'
        };
        
        // Build trigger rule dynamically
        String triggerRule = buildTriggerRule(datasetApiNames);
        
        if(String.isBlank(triggerRule)) {
            System.debug('Error: Cannot schedule Field Inventory recipe - trigger rule is empty');
            return;
        }
        
        Map<String, Object> schedulePayload = new Map<String, Object>{
            'triggerRule' => triggerRule,
            'frequency' => 'eventdriven',
            'notificationLevel' => 'warnings'
        };
        
        Boolean success = scheduleRecipe(recipeId, FIELD_INVENTORY_KYNI, schedulePayload);
        if(success) {
            System.debug('✓ Successfully scheduled (Event-based): ' + FIELD_INVENTORY_KYNI);
        }
    }
    
    /**
     * Schedule Jobs (Kyni) - Time-based (Daily at 5:00 AM)
     */
    private static void scheduleJobsRecipe(String recipeId) {
        Map<String, Object> schedulePayload = new Map<String, Object>{
            'frequency' => 'weekly',
            'notificationLevel' => 'warnings',
            'time' => new Map<String, String>{
                'hour' => '5',
                'minute' => '0'
            },
            'daysOfWeek' => new List<String>{'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'}
        };
        
        Boolean success = scheduleRecipe(recipeId, JOBS_KYNI, schedulePayload);
        if(success) {
            System.debug('✓ Successfully scheduled (Time-based - Daily 5:00 AM): ' + JOBS_KYNI);
        }
    }
    
    /**
     * Schedule Recipes (Kyni) - Event-based
     */
    private static void scheduleRecipesRecipe(String recipeId) {
        // Define dataset API names
        List<String> datasetApiNames = new List<String>{
            'Recipe_Schedules_Kyni_API'
        };
        
        // Build trigger rule dynamically
        String triggerRule = buildTriggerRule(datasetApiNames);
        
        if(String.isBlank(triggerRule)) {
            System.debug('Error: Cannot schedule Recipes recipe - trigger rule is empty');
            return;
        }
        
        Map<String, Object> schedulePayload = new Map<String, Object>{
            'triggerRule' => triggerRule,
            'frequency' => 'eventdriven',
            'notificationLevel' => 'warnings'
        };
        
        Boolean success = scheduleRecipe(recipeId, RECIPES_KYNI, schedulePayload);
        if(success) {
            System.debug('✓ Successfully scheduled (Event-based): ' + RECIPES_KYNI);
        }
    }

    private static void checkAndScheduleUsageAdoption(String recipeId) {
        System.debug('Checking required datasets for Usage Adoption Enrichment (Kyni)...');

        String waveChangeId      = fetchDatasetId('WaveChangeWithUsers');
        String waveInteractionId = fetchDatasetId('WaveInteractionWithUsers');

        if (String.isBlank(waveChangeId)) {
            System.debug('✗ Dataset not found: WaveChangeWithUsers — skipping ' + USAGE_ADOPTION_KYNI);
            return;
        }
        if (String.isBlank(waveInteractionId)) {
            System.debug('✗ Dataset not found: WaveInteractionWithUsers — skipping ' + USAGE_ADOPTION_KYNI);
            return;
        }

        System.debug('✓ Both datasets found:');
        System.debug('  WaveChangeWithUsers ID     : ' + waveChangeId);
        System.debug('  WaveInteractionWithUsers ID: ' + waveInteractionId);

        scheduleUsageAdoptionRecipe(recipeId);
    }

    private static String fetchDatasetId(String datasetName) {
        try {
            String endpoint = NC + '/services/data/' + API_VERSION + '/wave/datasets/' + datasetName;

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                String datasetId = (String) responseMap.get('id');

                if (String.isNotBlank(datasetId)) {
                    System.debug('Found dataset [' + datasetName + '] → ID: ' + datasetId);
                    return datasetId;
                } else {
                    System.debug('Dataset [' + datasetName + '] response had no id field.');
                }
            } else if (res.getStatusCode() == 404) {
                System.debug('Dataset not found (404): ' + datasetName);
            } else {
                System.debug('Unexpected response for dataset [' + datasetName + '] — Status: ' + res.getStatusCode() + ' Body: ' + res.getBody());
            }
        } catch (Exception e) {
            System.debug('Exception in fetchDatasetId for [' + datasetName + ']: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
        }

        return null;
    }
    
    /**
     * Schedule Usage Adoption Enrichment (Kyni) - Time-based (Daily at 3:00 AM)
     */
    private static void scheduleUsageAdoptionRecipe(String recipeId) {

        // To find WaveChangeWithUsers & WaveInteractionWithUsers datasets
        

        Map<String, Object> schedulePayload = new Map<String, Object>{
            'frequency' => 'weekly',
            'notificationLevel' => 'warnings',
            'time' => new Map<String, String>{
                'hour' => '3',
                'minute' => '0'
            },
            'daysOfWeek' => new List<String>{'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'}
        };
        
        Boolean success = scheduleRecipe(recipeId, USAGE_ADOPTION_KYNI, schedulePayload);
        if(success) {
            System.debug('✓ Successfully scheduled (Time-based - Daily 3:00 AM): ' + USAGE_ADOPTION_KYNI);
        }
    }
    
    /**
     * Generic method to schedule a recipe
     */
    private static Boolean scheduleRecipe(String recipeId, String recipeName, Map<String, Object> schedulePayload) {
        try {
            // Build endpoint URL
            // String endpoint = getBaseUrl() + '/services/data/' + API_VERSION + '/wave/asset/' + recipeId + '/schedule';
            String endpoint = NC + '/services/data/' + API_VERSION + '/wave/asset/' + recipeId + '/schedule';
            
            // Create HTTP request
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('PUT');
            // req.setHeader('Authorization', 'Bearer ' + getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(schedulePayload));
            req.setTimeout(120000);
            
            System.debug('Scheduling ' + recipeName + ' with payload: ' + JSON.serialize(schedulePayload));
            
            // Send request
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if(res.getStatusCode() == 200 || res.getStatusCode() == 204) {
                System.debug('Recipe scheduled successfully: ' + recipeName);
                if(String.isNotBlank(res.getBody())) {
                    System.debug('Response: ' + res.getBody());
                }
                return true;
            } else {
                System.debug('Error scheduling recipe: ' + recipeName);
                System.debug('Status: ' + res.getStatusCode());
                System.debug('Response: ' + res.getBody());
                return false;
            }
        } catch(Exception e) {
            System.debug('Exception scheduling recipe ' + recipeName + ': ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            return false;
        }
    }
    
    /**
     * Fetch recipe information (both ID and targetDataflowId)
     */
    private static RecipeInfo fetchRecipeInfo(String recipeName) {
        try {
            // Build endpoint URL
            // String endpoint = getBaseUrl() + '/services/data/' + API_VERSION + '/wave/recipes?q=' + EncodingUtil.urlEncode(recipeName, 'UTF-8');
            String endpoint = NC + '/services/data/' + API_VERSION + '/wave/recipes?q=' + EncodingUtil.urlEncode(recipeName, 'UTF-8');
            
            // Create HTTP request
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);
            
            // Send request
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if(res.getStatusCode() == 200) {
                // Parse response
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> recipes = (List<Object>) responseMap.get('recipes');
                
                if(recipes != null && !recipes.isEmpty()) {
                    Map<String, Object> recipe = (Map<String, Object>) recipes[0];
                    String recipeId = (String) recipe.get('id');
                    String targetDataflowId = (String) recipe.get('targetDataflowId');
                    
                    RecipeInfo info = new RecipeInfo();
                    info.recipeId = recipeId;
                    info.targetDataflowId = targetDataflowId;
                    info.recipeName = recipeName;
                    
                    System.debug('Found recipe info for ' + recipeName);
                    System.debug('Recipe ID: ' + recipeId);
                    System.debug('Target Dataflow ID: ' + targetDataflowId);
                    
                    return info;
                }
            } else {
                System.debug('Error fetching recipe: ' + recipeName);
                System.debug('Status: ' + res.getStatusCode());
                System.debug('Body: ' + res.getBody());
            }
        } catch(Exception e) {
            System.debug('Exception in fetchRecipeInfo for ' + recipeName + ': ' + e.getMessage());
        }
        
        return null;
    }
    
    /**
     * Run dataflow jobs for all fetched recipes
     * This triggers an immediate run regardless of schedule type
     */
    private static void runDataflowJobs(Map<String, RecipeInfo> recipeInfoMap) {
        Integer successCount = 0;
        Integer failCount = 0;
        
        for(String recipeName : recipeInfoMap.keySet()) {
            RecipeInfo info = recipeInfoMap.get(recipeName);
            Boolean success = triggerDataflowJob(recipeName, info.targetDataflowId);
            
            if(success) {
                successCount++;
                System.debug(' Successfully triggered dataflow job for: ' + recipeName);
            } else {
                failCount++;
                System.debug(' Failed to trigger dataflow job for: ' + recipeName);
            }
        }
        
        System.debug('Recipe Execution Summary:');
        System.debug('  Success: ' + successCount + ' recipes');
        System.debug('  Failed: ' + failCount + ' recipes');
    }
    
    /**
     * Trigger a single dataflow job
     */
    private static Boolean triggerDataflowJob(String recipeName, String dataflowId) {
        try {
            // Build endpoint URL
            // String endpoint = getBaseUrl() + '/services/data/' + API_VERSION + '/wave/dataflowjobs';
            String endpoint = NC + '/services/data/' + API_VERSION + '/wave/dataflowjobs';
            
            // Build request body
            Map<String, String> requestBody = new Map<String, String>{
                'dataflowId' => dataflowId,
                'command' => 'start'
            };
            
            // Create HTTP request
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            // req.setHeader('Authorization', 'Bearer ' + getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(requestBody));
            req.setTimeout(120000);
            
            System.debug('Starting dataflow job for: ' + recipeName);
            
            // Send request
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if(res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                System.debug('Dataflow job started successfully for ' + recipeName);
                if(String.isNotBlank(res.getBody())) {
                    System.debug('Response: ' + res.getBody());
                }
                return true;
            } else {
                System.debug('Error starting dataflow job for ' + recipeName);
                System.debug('Status: ' + res.getStatusCode());
                System.debug('Body: ' + res.getBody());
                return false;
            }
        } catch(Exception e) {
            System.debug('Exception in triggerDataflowJob for ' + recipeName + ': ' + e.getMessage());
            return false;
        }
    }
    
    /**
     * Get the base URL for the org
     */
    private static String getBaseUrl() {
        return URL.getOrgDomainUrl().toExternalForm();
    }
    
    /**
     * Get the session ID for authentication
     */
    private static String getSessionId() {
        return UserInfo.getSessionId();
    }
    
    /**
     * Clear the dataset ID cache (useful for testing or when datasets are recreated)
     */
    public static void clearDatasetCache() {
        datasetIdCache.clear();
        System.debug('Dataset ID cache cleared');
    }
    
    /**
     * Inner class to hold recipe information
     */
    public class RecipeInfo {
        public String recipeId;
        public String targetDataflowId;
        public String recipeName;
    }
}