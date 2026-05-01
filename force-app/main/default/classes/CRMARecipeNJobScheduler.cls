/**
* @File Name : CRMARecipeNJobScheduler.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : September 16, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 16, 2025 |   | Initial Version
**/

global class CRMARecipeNJobScheduler implements Schedulable, Database.AllowsCallouts {
    global void execute(SchedulableContext sc) {
		// Abort this scheduled job after execution
        System.abortJob(sc.getTriggerId());
        
        // Execute the queueable job
        System.enqueueJob(new CRMARecipeSyncQueueable());
    }
}

//  both APIs can be run once a day at 2am.