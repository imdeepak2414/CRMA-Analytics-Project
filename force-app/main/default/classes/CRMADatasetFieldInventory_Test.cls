@isTest
public class CRMADatasetFieldInventory_Test {
    @testSetup
    static void setupTestData() {
        List<CRMA_Dataset_Field_Inventory__c> testRecords = new List<CRMA_Dataset_Field_Inventory__c>();

        for (Integer i = 1; i <= 3; i++) {
            testRecords.add(new CRMA_Dataset_Field_Inventory__c(
                Dataset_Unique_Key__c = 'DS_KEY_' + i,
                Field_Deleted__c = false
            ));
        }

        insert testRecords;
    }
    
     @IsTest
    static void testBatchExecution() {
        // Register our combined mock for all callouts
        Test.setMock(HttpCalloutMock.class, new CRMADatasetUnifiedMock());

        // Start test context
        Test.startTest();
        CRMADatasetFieldInventory batch = new CRMADatasetFieldInventory();
        Database.executeBatch(batch, 100);
        Test.stopTest();

        // Verify data after batch run
        List<CRMA_Dataset_Field_Inventory__c> records = [
            SELECT Id, Dataset_Unique_Key__c, Field_Deleted__c
            FROM CRMA_Dataset_Field_Inventory__c
        ];

        System.assert(records.size() > 0, 'Batch should insert or update records');

        // Verify that previously existing records may be marked deleted or updated
        Boolean hasDeleted = false;
        for (CRMA_Dataset_Field_Inventory__c rec : records) {
            if (rec.Field_Deleted__c) {
                hasDeleted = true;
                break;
            }
        }
        System.assertEquals(true, hasDeleted, 'Some old records should be marked deleted');
    }

    // 🔹 Step 3: Schedule Test
    @IsTest
    static void testScheduleExecution() {
        Test.setMock(HttpCalloutMock.class, new CRMADatasetUnifiedMock());
        Test.startTest();
        String CRON_EXP = '0 0 12 * * ?';
        CRMADatasetFieldInventory sched = new CRMADatasetFieldInventory();
        System.schedule('Test CRMADatasetFieldInventory', CRON_EXP, sched);
        Test.stopTest();
    }
}