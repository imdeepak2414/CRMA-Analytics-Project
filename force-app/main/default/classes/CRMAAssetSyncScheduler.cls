/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMAAssetSyncScheduler
 * Author          : <YourName>
 * Created Date    : August 26, 2025
 * Last Modified By: <YourName>
 * Last Modified On: August 26, 2025
 * Description     : Schedulable class that aborts itself after a single execution
 *                   and enqueues CRMAAssetSyncQueueable to perform asset sync.
 * Change History  :
 *  Date             │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  August 26, 2025  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
public with sharing class CRMAAssetSyncScheduler implements Schedulable, Database.AllowsCallouts {

    /**
     * @description Schedulable entry point. Aborts this scheduled job immediately
     *              after execution so it runs only once, then enqueues
     *              CRMAAssetSyncQueueable to perform the asset sync operation.
     * @param sc The SchedulableContext provided by the platform.
     */
    public void execute(SchedulableContext sc) {
        System.abortJob(sc.getTriggerId());
        System.enqueueJob(new CRMAAssetSyncQueueable());
    }
}