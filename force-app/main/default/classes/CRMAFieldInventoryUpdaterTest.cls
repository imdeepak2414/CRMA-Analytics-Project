@IsTest
private class CRMAFieldInventoryUpdaterTest {

    @IsTest
    static void testCRMAFieldInventoryUpdater() {
        // Step 1: Create dummy inventory records
        List<CRMA_Dataset_Field_Inventory__c> invList = new List<CRMA_Dataset_Field_Inventory__c>();
        for (Integer i = 0; i < 3; i++) {
            invList.add(new CRMA_Dataset_Field_Inventory__c(
                Dataset_API_Name__c = 'Dataset_' + i,
                Field_API_Name__c = 'Field_' + i,
                Field_Deleted__c = false
            ));
        }
        insert invList;

        // Step 2: Mapping dataset → recipe
        Map<String, String> datasetToRecipeMap = new Map<String, String>{
            'Dataset_0' => 'Recipe_API_0|Human_Recipe_0',
            'Dataset_1' => 'Recipe_API_1|Human_Recipe_1'
        };

        // Step 3: Run batch
        Test.startTest();
        Database.executeBatch(new CRMAFieldInventoryUpdater(datasetToRecipeMap), 200);
        Test.stopTest();

        // Step 4: Verify updates
        List<CRMA_Dataset_Field_Inventory__c> updatedList = [
            SELECT Id, Dataset_API_Name__c, Recipe_API_Name__c, Recipe_Human_Readable_Name__c
            FROM CRMA_Dataset_Field_Inventory__c
        ];

        Integer updatedCount = 0;
        for (CRMA_Dataset_Field_Inventory__c rec : updatedList) {
            if (rec.Dataset_API_Name__c == 'Dataset_0') {
                System.assertEquals('Recipe_API_0', rec.Recipe_API_Name__c);
                System.assertEquals('Human_Recipe_0', rec.Recipe_Human_Readable_Name__c);
                updatedCount++;
            } else if (rec.Dataset_API_Name__c == 'Dataset_1') {
                System.assertEquals('Recipe_API_1', rec.Recipe_API_Name__c);
                System.assertEquals('Human_Recipe_1', rec.Recipe_Human_Readable_Name__c);
                updatedCount++;
            } else {
                System.assertEquals(null, rec.Recipe_API_Name__c);
            }
        }

        System.assertEquals(2, updatedCount, 'Exactly 2 records should be updated.');
    }
}