/**
* @File Name : CRMARecipeSyncBatch.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : September 3, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 3, 2025 |   | Initial Version
**/
public class CRMARecipeSyncBatch implements Database.Batchable<CRMA_Recipe__c> {
    private List<CRMA_Recipe__c> latestRecipe;
    private static final String NC = 'callout:CRMA_SF_API';
    
    public CRMARecipeSyncBatch(List<CRMA_Recipe__c> latestRecipe) {
        this.latestRecipe = latestRecipe;
    }
    
    public Iterable<CRMA_Recipe__c> start(Database.BatchableContext bc) {
        return latestRecipe;
    }
    
    public void execute(Database.BatchableContext bc, List<CRMA_Recipe__c> scope) {
        Set<String> recipeIds = new Set<String>();
        for (CRMA_Recipe__c rec : scope) {
            if (rec.Recipe_Id__c != null)
                recipeIds.add(rec.Recipe_Id__c);
        }
        
        Map<String, CRMA_Recipe__c> existingMap = new Map<String, CRMA_Recipe__c>(
            [SELECT Id, Recipe_Id__c FROM CRMA_Recipe__c WHERE Recipe_Id__c IN :recipeIds]
        );
        
        List<CRMA_Recipe__c> toUpsert = new List<CRMA_Recipe__c>();
        List<CRMA_Recipe__c> recordsNeedingProcessing = new List<CRMA_Recipe__c>();
        
        for (CRMA_Recipe__c rec : scope) {
            if (rec.Recipe_Id__c == null) continue;
            
            if (existingMap.containsKey(rec.Recipe_Id__c)) {
                rec.Id = existingMap.get(rec.Recipe_Id__c).Id;
            }
            
            // Check if record needs Run_Schedule_After processing
            if (String.isNotBlank(rec.Run_Schedule_After_ID__c)) {
                recordsNeedingProcessing.add(rec);
            }
            
            toUpsert.add(rec);
        }
        
        if (!toUpsert.isEmpty()) {
            upsert toUpsert CRMA_Recipe__c.Recipe_Id__c;
        }
        
        // Enqueue processing for Run_Schedule_After_ID__c
        if (!recordsNeedingProcessing.isEmpty()) {
            System.enqueueJob(new RunScheduleAfterProcessor(recordsNeedingProcessing));
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        System.debug('CRMA Recipe Sync completed. Total: ' + latestRecipe.size());
        System.enqueueJob(new CRMAAssetServiceHelper('recipe'));
    }
    
    public static String getRunScheduleAfterName(String assetId) {
        if (String.isBlank(assetId)) {
            throw new CalloutException('Asset ID cannot be blank.');
        }
        
        // Determine endpoint based on prefix
        String endpoint;
        if (assetId.startsWith('0Fb')) {
            endpoint = '/services/data/v62.0/wave/datasets/' + assetId;
        } else if (assetId.startsWith('02K')) {
            endpoint = '/services/data/v62.0/wave/dataflows/' + assetId;
        } else if (assetId.startsWith('05v')) {
            endpoint = '/services/data/v62.0/wave/recipes/' + assetId + '?format=R3';
        } else {
            throw new CalloutException('Unsupported asset type for Id: ' + assetId);
        }
        
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + endpoint);
        req.setEndpoint(NC + endpoint);
        req.setMethod('GET');
        // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');
        
        HttpResponse res = http.send(req);
        
        if (res.getStatusCode() == 200) {
            Map<String, Object> assetJson = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
            String assetLabel = (String)assetJson.get('label');
            return assetLabel;
        } else {
            throw new CalloutException(
                'Failed to fetch asset details. Status: ' + res.getStatus() + 
                ' - Response: ' + res.getBody()
            );
        }
    }
}

/*
public class CRMARecipeSyncBatch implements Database.Batchable<CRMA_Recipe__c> {

    private List<CRMA_Recipe__c> latestRecipe;

    public CRMARecipeSyncBatch(List<CRMA_Recipe__c> latestRecipe) {
        this.latestRecipe = latestRecipe;
    }

    public Iterable<CRMA_Recipe__c> start(Database.BatchableContext bc) {
        return latestRecipe;
    }

    public void execute(Database.BatchableContext bc, List<CRMA_Recipe__c> scope) {
        Set<String> recipeIds = new Set<String>();
        for (CRMA_Recipe__c rec : scope) {
            if (rec.Recipe_Id__c != null)
                recipeIds.add(rec.Recipe_Id__c);
        }

        Map<String, CRMA_Recipe__c> existingMap = new Map<String, CRMA_Recipe__c>(
            [SELECT Id, Recipe_Id__c FROM CRMA_Recipe__c WHERE Recipe_Id__c IN :recipeIds]
        );

        List<CRMA_Recipe__c> toUpsert = new List<CRMA_Recipe__c>();
        for (CRMA_Recipe__c rec : scope) {
            if (rec.Recipe_Id__c == null) continue;
            if (existingMap.containsKey(rec.Recipe_Id__c)) {
                rec.Id = existingMap.get(rec.Recipe_Id__c).Id;
            }
            toUpsert.add(rec);
        }

        if (!toUpsert.isEmpty()) {
            upsert toUpsert CRMA_Recipe__c.Recipe_Id__c;
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('CRMA Recipe Sync completed. Total: ' + latestRecipe.size());
        System.enqueueJob(new CRMAAssetServiceHelper('recipe'));
    }


    // Main method
    public static String getRunScheduleAfterName(String assetId) {
        if (String.isBlank(assetId)) {
            throw new AuraHandledException('Asset ID cannot be blank.');
        }

        // Determine endpoint based on prefix
        String endpoint;
        if (assetId.startsWith('0Fb')) {
            endpoint = '/services/data/v62.0/wave/datasets/' + assetId;
        } else if (assetId.startsWith('02K')) {
            endpoint = '/services/data/v62.0/wave/dataflows/' + assetId;
        } else if (assetId.startsWith('05v')) {
            endpoint = '/services/data/v62.0/wave/recipes/' + assetId + '?format=R3';
        } else {
            throw new AuraHandledException('Unsupported asset type for Id: ' + assetId);
        }

        // Perform REST callout
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + endpoint);
        req.setMethod('GET');
        req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');

        HttpResponse res = http.send(req);

        if (res.getStatusCode() == 200) {
            Map<String,Object> assetJson = (Map<String,Object>)JSON.deserializeUntyped(res.getBody());
            String assetLabel = (String)assetJson.get('label');
            return assetLabel;
        } else {
            throw new AuraHandledException(
                'Failed to fetch asset details. Status: ' + res.getStatus() + 
                ' - Response: ' + res.getBody()
            );
        }
    }
}
*/