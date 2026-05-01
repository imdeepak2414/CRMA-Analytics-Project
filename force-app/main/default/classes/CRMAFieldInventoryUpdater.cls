/**
* @File Name : CRMAFieldInventoryUpdater.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 10, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 10, 2025 |   | Initial Version
**/

public class CRMAFieldInventoryUpdater implements Database.Batchable<SObject>, Database.Stateful {

    private Map<String, String> datasetToRecipeMap;

    public CRMAFieldInventoryUpdater(Map<String, String> allRecipeData) {
        this.datasetToRecipeMap = allRecipeData;
    }

    public Database.QueryLocator start(Database.BatchableContext BC) {
        // Use QueryLocator to fetch up to 50 million records
        return Database.getQueryLocator([
            SELECT Id, Dataset_API_Name__c, Field_API_Name__c,
                   Recipe_API_Name__c, Recipe_Human_Readable_Name__c,
                   Dataset_Unique_Key__c
            FROM CRMA_Dataset_Field_Inventory__c
            WHERE Field_Deleted__c = false
        ]);
    }

    public void execute(Database.BatchableContext BC, List<CRMA_Dataset_Field_Inventory__c> scope) {
        List<CRMA_Dataset_Field_Inventory__c> toUpdate = new List<CRMA_Dataset_Field_Inventory__c>();

        for (CRMA_Dataset_Field_Inventory__c rec : scope) {
            if (datasetToRecipeMap.containsKey(rec.Dataset_API_Name__c)) {
                String recipeKey = datasetToRecipeMap.get(rec.Dataset_API_Name__c);
                String[] parts = recipeKey.split('\\|');
                rec.Recipe_API_Name__c = (parts.size() > 0) ? parts[0] : null;
                rec.Recipe_Human_Readable_Name__c = (parts.size() > 1) ? parts[1] : null;
                toUpdate.add(rec);
            }
        }

        if (!toUpdate.isEmpty()) {
            Database.update(toUpdate, false); // partial success
        }
    }

    public void finish(Database.BatchableContext BC) {
        if (!Test.isRunningTest()) 
        {
            System.enqueueJob(new CRMAAssetServiceHelper('fieldInventory'));
        }
        System.debug(' Field Inventory update completed successfully.');
    }
}