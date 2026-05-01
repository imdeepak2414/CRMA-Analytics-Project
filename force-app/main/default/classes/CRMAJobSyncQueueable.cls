/**
* @File Name : CRMAJobSyncQueueable.cls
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

public class CRMAJobSyncQueueable implements Queueable, Database.AllowsCallouts {
    public void execute(QueueableContext context) {
        System.debug('CRMAJobSyncQueueable Called');
        CRMARecipeJobService.syncJobs();
        // CRMAAssetService.syncJobs();
    }
}