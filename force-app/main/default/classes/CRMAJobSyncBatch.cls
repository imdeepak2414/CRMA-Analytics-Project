public class CRMAJobSyncBatch 
    implements Database.Batchable<SObject>, Database.Stateful, Database.AllowsCallouts {
	
    private List<CRMA_Job__c> latestJob;

    public CRMAJobSyncBatch(List<CRMA_Job__c> latestJob) {
        this.latestJob = latestJob;
    }

    public Iterable<CRMA_Job__c> start(Database.BatchableContext bc) {
        return latestJob;
    }

    public void execute(Database.BatchableContext bc, List<CRMA_Job__c> scope) {
        System.debug('scope ' + scope);

        // Step 1: Populate Recipe fields
        for (CRMA_Job__c rec : scope) {
            if (String.isNotBlank(rec.Recipe_Url__c) && rec.Job_Type__c.contains('recipe')) {
                try {
                    Map<String, String> recipeMap = CRMARecipeJobService.getCRMARecipes(rec.Recipe_Url__c);
                    System.debug('recipemap : '+recipeMap);
                    if (recipeMap != null && rec.Status__c == 'Success') {
                        rec.Recipe_Id__c   = recipeMap.get('recipeId');
                        rec.Recipe_Name__c = recipeMap.get('recipeName');
                    }else if (recipeMap != null && rec.Status__c == 'Failure') {
                        rec.Recipe_Id__c   = recipeMap.get('recipeId');
                        String inputStr = rec.Origin__c;
                        String suffix = '_recipe';
                        if (inputStr.endsWith(suffix)) {
                            inputStr = inputStr.substring(0, inputStr.length() - suffix.length());
                        }
                        rec.Recipe_Name__c = inputStr;
                    }
                } catch (Exception ex) {
                    System.debug('Failed to fetch recipe for URL ' + rec.Recipe_Url__c + ' : ' + ex.getMessage());
                }
            }
        }

        // Step 2: Fetch existing jobs
        Map<String, CRMA_Job__c> existingMap = new Map<String, CRMA_Job__c>();
        for (CRMA_Job__c rec : [
            SELECT Id, Job_Id__c
            FROM CRMA_Job__c
        ]) {
            existingMap.put(rec.Job_Id__c, rec);
        }

        // Step 3: Deduplicate scope
        Map<String, CRMA_Job__c> uniqueMap = new Map<String, CRMA_Job__c>();
        for (CRMA_Job__c rec : scope) {
            if (rec.Job_Id__c == null) continue;

            if (existingMap.containsKey(rec.Job_Id__c)) {
                rec.Id = existingMap.get(rec.Job_Id__c).Id;
            }

            uniqueMap.put(rec.Job_Id__c, rec);
        }   

        // Step 4: Upsert
        List<CRMA_Job__c> toUpsert = new List<CRMA_Job__c>(uniqueMap.values());
        if (!toUpsert.isEmpty()) {
            upsert toUpsert;
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('CRMA Job Sync completed. Total jobs: ' + latestJob.size());
        System.enqueueJob(new CRMAAssetServiceHelper('job'));
    }

    public static void deleteCRMAJobsRecords() {
        try {  
            List<CRMA_Job__c> allJobs = [Select Id from CRMA_Job__c where CreatedDate = Today];
            Database.Delete(allJobs, false);
        }catch(DmlException ex) {
            throw new DmlException('Error in CRMAJobSyncBatch.deleteCRMAJobsRecords() method ' + ex.getMessage() + ' at Line ' +  ex.getLineNumber());
        }
    }

    
}


/**
* @File Name : CRMAJobSyncBatch.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : September 4, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 4, 2025 |   | Initial Version
**/

// public class CRMAJobSyncBatch implements Database.Batchable<SObject>, Database.Stateful {
	
// 	private List<CRMA_Job__c> latestJob;

// 	public CRMAJobSyncBatch(List<CRMA_Job__c> latestJob) {
//         this.latestJob = latestJob;
//     }

//     public List<CRMA_Job__c> start(Database.BatchableContext bc) {
//         return latestJob;
//     }

//     public void execute(Database.BatchableContext bc, List<CRMA_Job__c> scope) {
//         System.debug('scope ' + scope);
//         // for(CRMA_Job__c rec : scope) {
//         //     // --- NEW LOGIC: populate Recipe fields ---
//         //     if (String.isNotBlank(rec.Recipe_Url__c)) {
//         //         try {
//         //             Map<String, String> recipeMap = CRMAAssetService.getCRMARecipes(rec.Recipe_Url__c);
//         //             if (recipeMap != null) {
//         //                 rec.Recipe_Id__c   = recipeMap.get('recipeId');
//         //                 rec.Recipe_Name__c = recipeMap.get('recipeName');
//         //             }
//         //         } catch (Exception ex) {
//         //             System.debug('Failed to fetch recipe for URL ' + rec.Recipe_Url__c + ' : ' + ex.getMessage());
//         //         }
//         //     }
//         // }
//         // Fetch existing jobs from DB
//         Map<String, CRMA_Job__c> existingMap = new Map<String, CRMA_Job__c>();
//         for (CRMA_Job__c rec : [
//             SELECT Id, Job_Id__c
//             FROM CRMA_Job__c
//         ]) {
//             existingMap.put(rec.Job_Id__c, rec);
//         }
//         System.debug('existingMap ' + existingMap);

//         // Deduplicate incoming list by Job_Id__c
//         Map<String, CRMA_Job__c> uniqueMap = new Map<String, CRMA_Job__c>();
//         Set<String> latestIds = new Set<String>();

//         for (CRMA_Job__c rec : latestJob) {
//             if (rec.Job_Id__c == null) continue; // safety
            

//             latestIds.add(rec.Job_Id__c);

//             if (existingMap.containsKey(rec.Job_Id__c)) {
//                 CRMA_Job__c dbRec = existingMap.get(rec.Job_Id__c);
//                 rec.Id = dbRec.Id; // reuse existing record
//             }


//             // put into map (dedupes automatically by Job_Id__c)
//             uniqueMap.put(rec.Job_Id__c, rec);
//         }

//         List<CRMA_Job__c> toUpsert = new List<CRMA_Job__c>(uniqueMap.values());
//         System.debug('toUpsert ' + toUpsert);

//         if (!toUpsert.isEmpty()) {
//             // use external Id field if defined
//             upsert toUpsert;
//         }
//     }
//     public void finish(Database.BatchableContext bc) {
//         System.debug('CRMA Asset Sync completed. Total assets: ' + latestJob.size());
//         System.enqueueJob(new CRMAAssetServiceHelper('job'));
//     }
// }