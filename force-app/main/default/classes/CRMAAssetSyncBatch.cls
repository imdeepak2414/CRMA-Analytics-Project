/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMAAssetSyncBatch
 * Author          : <YourName>
 * Created Date    : August 26, 2025
 * Last Modified By: <YourName>
 * Last Modified On: August 26, 2025
 * Description     : Batchable class that syncs CRMA assets by upserting new or
 *                   updated records, marking missing ones as deleted, and purging
 *                   assets deleted more than 30 days ago.
 * Change History  :
 *  Date             │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  August 26, 2025  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
public with sharing class CRMAAssetSyncBatch implements Database.Batchable<SObject>, Database.Stateful {

    private List<CRMA_Asset__c> latestAssets;

    /**
     * @description Constructor that accepts the latest asset records to process.
     * @param latestAssets List of CRMA_Asset__c records retrieved from the external source.
     */
    public CRMAAssetSyncBatch(List<CRMA_Asset__c> latestAssets) {
        this.latestAssets = latestAssets;
    }

    /**
     * @description Returns the scope of records to process — the latest assets
     *              passed in via the constructor.
     * @param bc The BatchableContext provided by the platform.
     * @return   List of CRMA_Asset__c records to process in execute().
     */
    public List<CRMA_Asset__c> start(Database.BatchableContext bc) {
        return latestAssets;
    }

    /**
     * @description Processes each batch scope by upserting new and updated assets,
     *              marking missing assets as deleted, and purging assets that have
     *              been deleted for more than 30 days.
     * @param bc    The BatchableContext provided by the platform.
     * @param scope The current batch of CRMA_Asset__c records to process.
     */
    public void execute(Database.BatchableContext bc, List<CRMA_Asset__c> scope) {
        Date thirtyDaysAgo = Date.today().addDays(-30);

        Map<String, CRMA_Asset__c> existingMap = new Map<String, CRMA_Asset__c>();
        List<CRMA_Asset__c> toDelete = new List<CRMA_Asset__c>();

        for (CRMA_Asset__c rec : [
            SELECT Id, Asset_Id__c, Is_Deleted__c, Date_Deleted__c
            FROM CRMA_Asset__c
            WHERE Asset_Id__c != null
            LIMIT 50000
        ]) {
            existingMap.put(rec.Asset_Id__c, rec);
            if (rec.Is_Deleted__c && rec.Date_Deleted__c != null && rec.Date_Deleted__c < thirtyDaysAgo) {
                toDelete.add(rec);
            }
        }

        upsertLatestAssets(existingMap);
        markMissingAsDeleted(existingMap);
        purgeOldDeletedAssets(toDelete);
    }

    /**
     * @description Finalize the batch job by enqueuing the asset service helper
     *              to continue downstream processing.
     * @param bc The BatchableContext provided by the platform.
     */
    public void finish(Database.BatchableContext bc) {
        System.enqueueJob(new CRMAAssetServiceHelper('assets'));
    }

    // ──────────────────────────────────────────────────────────────────
    // Private helpers — extracted to reduce cyclomatic complexity
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Builds a deduplicated upsert list from latestAssets, merging
     *              existing record Ids and clearing deleted flags where applicable.
     * @param existingMap Map of Asset_Id__c to existing CRMA_Asset__c records.
     */
    private void upsertLatestAssets(Map<String, CRMA_Asset__c> existingMap) {
        Map<String, CRMA_Asset__c> uniqueMap = new Map<String, CRMA_Asset__c>();

        for (CRMA_Asset__c asset : latestAssets) {
            if (asset.Asset_Id__c == null) {
                continue;
            }
            if (existingMap.containsKey(asset.Asset_Id__c)) {
                CRMA_Asset__c dbRec = existingMap.get(asset.Asset_Id__c);
                asset.Id             = dbRec.Id;
                asset.Is_Deleted__c  = false;
                asset.Date_Deleted__c = null;
            }
            uniqueMap.put(asset.Asset_Id__c, asset);
        }

        List<CRMA_Asset__c> toUpsert = new List<CRMA_Asset__c>(uniqueMap.values());
        if (!toUpsert.isEmpty()) {
            upsert toUpsert;
        }
    }

    /**
     * @description Marks any existing asset not present in latestAssets as deleted
     *              by setting Is_Deleted__c = true and stamping Date_Deleted__c.
     * @param existingMap Map of Asset_Id__c to existing CRMA_Asset__c records.
     */
    private void markMissingAsDeleted(Map<String, CRMA_Asset__c> existingMap) {
        Set<String> latestIds = new Set<String>();
        for (CRMA_Asset__c asset : latestAssets) {
            if (asset.Asset_Id__c != null) {
                latestIds.add(asset.Asset_Id__c);
            }
        }

        List<CRMA_Asset__c> toMarkDeleted = new List<CRMA_Asset__c>();
        for (CRMA_Asset__c rec : existingMap.values()) {
            if (!latestIds.contains(rec.Asset_Id__c) && !rec.Is_Deleted__c) {
                rec.Is_Deleted__c    = true;
                rec.Date_Deleted__c  = System.now();
                toMarkDeleted.add(rec);
            }
        }

        if (!toMarkDeleted.isEmpty()) {
            update toMarkDeleted;
        }
    }

    /**
     * @description Hard-deletes assets that have been marked deleted for more
     *              than 30 days using allOrNone = false to allow partial success.
     * @param toDelete List of CRMA_Asset__c records eligible for permanent deletion.
     */
    private void purgeOldDeletedAssets(List<CRMA_Asset__c> toDelete) {
        if (!toDelete.isEmpty()) {
            Database.delete(toDelete, false);
        }
    }
}