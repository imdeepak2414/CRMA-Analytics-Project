/**
* @File Name : CRMARecipeSyncQueueable.cls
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

public class CRMARecipeSyncQueueable implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext context) {
        system.debug('Batch Called CRMARecipeSyncQueueable');
        // CRMAAssetService.syncRecipe();
        CRMARecipeJobService.syncRecipe();
        if (!Test.isRunningTest()) {
            // System.enqueueJob(new CRMAJobSyncQueueable());
        }
        //System.enqueueJob(new CRMAJobSyncQueueable());
    }
}