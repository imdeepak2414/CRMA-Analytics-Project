/**
* @File Name : CRMAAssetServiceHelper.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : August 27, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | August 27, 2025 |   | Initial Version
**/
public class CRMAAssetServiceHelper implements Queueable, Database.AllowsCallouts {

    private String batchType;

    public CRMAAssetServiceHelper(String batchType) {
        this.batchType = batchType;
    }

    public void execute(QueueableContext context) {
        // Fetch CRMA Administration folder
        Folder adminFolder = [
            SELECT Id, DeveloperName
            FROM Folder
            WHERE DeveloperName = 'Analytics_Administrative_Tools_by_Kyni'
            LIMIT 1
        ];

        if (adminFolder == null) {
            return;
        }

        // Map of batchType → [label, apiName]
        Map<String, List<String>> datasetConfig = new Map<String, List<String>>{
            'assets' => new List<String>{ 'Assets (Kyni API)', 'Assets_Kyni_API' },
            'recipe' => new List<String>{ 'Recipe Schedules (Kyni API)', 'Recipe_Schedules_Kyni_API' },
            'job'    => new List<String>{ 'Job History (Kyni API)', 'Job_History_Kyni_API' },
            'fieldInventory' => new List<String>{ 'Field Inventory (Kyni API)', 'Field_Inventory_Kyni_API' },
            'fieldInventoryBusiness' => new List<String>{ 'Field Inventory Business Description (Kyni API)', 'Field_Inventory_Business_Description_Kyni_API' },
            'fieldAnalytics' => new List<String>{ 'Field Analytics (Kyni API)', 'Field_Analytics_Kyni_API' }
        };

        if (datasetConfig.containsKey(batchType)) {
            List<String> config = datasetConfig.get(batchType);

            CRMAAssetService.createDatasetWithData(
                config[1],          // Dataset API Name
                config[0],          // Dataset Label
                adminFolder.Id,     // Folder Id
                batchType           // Type
            );
        }
    }
}