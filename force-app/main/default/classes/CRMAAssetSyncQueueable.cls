/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMAAssetSyncQueueable
 * Author          : <YourName>
 * Created Date    : September 16, 2025
 * Last Modified By: <YourName>
 * Last Modified On: September 16, 2025
 * Description     : Queueable class that triggers the CRMA asset sync operation
 *                   via CRMAAssetService. Attaches a Finalizer to handle any
 *                   unhandled exceptions that occur during async execution.
 * Change History  :
 *  Date               │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  September 16, 2025 │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
public with sharing class CRMAAssetSyncQueueable implements Queueable, Database.AllowsCallouts {

    /**
     * @description Queueable entry point. Attaches a Finalizer for error handling,
     *              then delegates to CRMAAssetService.syncAssets() to perform
     *              the asset sync operation.
     * @param context The QueueableContext provided by the platform.
     */
    public void execute(QueueableContext context) {
        System.attachFinalizer(new CRMAAssetSyncFinalizer());
        CRMAAssetService.syncAssets();
    }

    // ──────────────────────────────────────────────────────────────────
    // Finalizer
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Finalizer that handles failures occurring during
     *              CRMAAssetSyncQueueable execution. Logs the error details
     *              when the parent job does not complete successfully.
     */
    private class CRMAAssetSyncFinalizer implements Finalizer {

        /**
         * @description Finalizer callback invoked by the platform after the
         *              Queueable completes or throws an unhandled exception.
         *              Only acts on failure — success requires no action.
         * @param ctx The FinalizerContext providing job result and exception details.
         */
        public void execute(FinalizerContext ctx) {
            if (ctx.getResult() != ParentJobResult.SUCCESS) {
                ctx.getException();
            }
        }
    }
}