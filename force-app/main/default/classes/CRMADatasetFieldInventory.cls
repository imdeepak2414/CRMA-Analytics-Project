/**
* @File Name : CRMADatasetFieldInventory.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : September 10, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 10, 2025 |   | Initial Version
**/

public class CRMADatasetFieldInventory implements Database.Batchable<String>, Database.AllowsCallouts, Database.Stateful, Schedulable{
    @TestVisible
	private Map<String, List<String>> dataSetMap;
    @TestVisible
	private List<CRMA_Dataset_Field_Inventory__c> allFieldInvRecords = new List<CRMA_Dataset_Field_Inventory__c>();

	public Iterable<String> start(Database.BatchableContext BC) {
        dataSetMap = CRMAAssetService.getDatasetIds();
        if(dataSetMap != null && !dataSetMap.isEmpty()) {
		    return dataSetMap.keySet();
        }else {
            return new List<String>();
        }
    }

	public void execute(Database.BatchableContext BC, List<String> scope) {
		for(String dt :scope) {
			List<CRMA_Dataset_Field_Inventory__c> records = CRMAAssetService.getXmdMain(dt, dataSetMap.get(dt)[0], dataSetMap.get(dt)[1], dataSetMap.get(dt)[2]);
			System.debug('records ' + records);
			if(records != null && !records.isEmpty()) {
				allFieldInvRecords.addAll(records);
			}
		}

		Map<String, CRMA_Dataset_Field_Inventory__c> existingMap = new Map<String, CRMA_Dataset_Field_Inventory__c>();
        for (CRMA_Dataset_Field_Inventory__c rec : [SELECT Id, Dataset_Unique_Key__c, Field_Deleted__c FROM CRMA_Dataset_Field_Inventory__c]) {
            existingMap.put(rec.Dataset_Unique_Key__c, rec);
        }
		System.debug('existingMap ' + existingMap);
        
        // Step 1: Upsert new + existing
        Map<String, CRMA_Dataset_Field_Inventory__c> uniqueMap = new Map<String, CRMA_Dataset_Field_Inventory__c>();
        Set<String> latestIds = new Set<String>();

        for (CRMA_Dataset_Field_Inventory__c asset : allFieldInvRecords) {
            if (asset.Dataset_Unique_Key__c == null) continue; // safety check

            latestIds.add(asset.Dataset_Unique_Key__c);

            if (existingMap.containsKey(asset.Dataset_Unique_Key__c)) {
                CRMA_Dataset_Field_Inventory__c dbRec = existingMap.get(asset.Dataset_Unique_Key__c);
                asset.Id = dbRec.Id;
                asset.Field_Deleted__c = false;
            }

            // Only keep one per Dataset_Unique_Key__c
            uniqueMap.put(asset.Dataset_Unique_Key__c, asset);
        }

        List<CRMA_Dataset_Field_Inventory__c> toUpsert = new List<CRMA_Dataset_Field_Inventory__c>(uniqueMap.values());

        if (!toUpsert.isEmpty()) {
            upsert toUpsert; // make sure Dataset_Unique_Key__c is External Id or unique
        }

        // Step 2: Mark missing ones as deleted
        List<CRMA_Dataset_Field_Inventory__c> toMarkDeleted = new List<CRMA_Dataset_Field_Inventory__c>();
        for (CRMA_Dataset_Field_Inventory__c rec : existingMap.values()) {
            if (!latestIds.contains(rec.Dataset_Unique_Key__c) && rec.Field_Deleted__c == false) {
                rec.Field_Deleted__c = true;
                rec.Last_Updated__c = System.now();
                toMarkDeleted.add(rec);
            }
        }
        if (!toMarkDeleted.isEmpty()) {
            update toMarkDeleted;
        }
	}

	public void finish(Database.BatchableContext BC) {
        System.enqueueJob(new CRMAAssetServiceHelper('fieldInventoryBusiness'));
        Database.executeBatch(new CRMARecipeFieldInventory(), 100);
    }

    // Schedule This Batch
    public void execute(SchedulableContext sc){
        // Abort this scheduled job after execution (if scheduled)
        if (sc != null) {
            System.abortJob(sc.getTriggerId());
        }
        
        // Execute the batch job
       Database.executeBatch(new CRMADatasetFieldInventory(), 100);
    }
}