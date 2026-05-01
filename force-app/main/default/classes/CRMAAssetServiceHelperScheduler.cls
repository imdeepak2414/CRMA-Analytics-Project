/**
* @File Name : CRMAAssetServiceHelperScheduler.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : November 25, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | November 25, 2025 |   | Initial Version
**/

public class CRMAAssetServiceHelperScheduler implements Schedulable {
    private String batchType;

    public CRMAAssetServiceHelperScheduler(String batchType) {
        this.batchType = batchType;
    }

    public void execute(SchedulableContext sc) {
        if (sc != null) {
            try {
                System.abortJob(sc.getTriggerId());
                System.debug('CRMAAssetServiceHelperScheduler self-aborted: ' + sc.getTriggerId());
            } catch (Exception e) {
                System.debug('Error self-aborting CRMAAssetServiceHelperScheduler: ' + e.getMessage());
            }
        }
        // This will actually run after the delay
        System.enqueueJob(new CRMAAssetServiceHelper(batchType));
    }
}