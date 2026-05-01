/**
* @File Name : CRMAAssetService.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : August 24, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | August 24, 2025 |   | Initial Version
**/

public class CRMAAssetService {
    
    private static final String API_VERSION = 'v62.0';
    private static final String NC = 'callout:CRMA_SF_API';

    // Create List of asset and pass into batch
    public static void syncAssets() {
        List<CRMA_Asset__c> latestAssets = new List<CRMA_Asset__c>();
        
        latestAssets.addAll(fetchAssets('Dashboard', 'dashboards'));
        latestAssets.addAll(fetchAssets('Dataset', 'datasets?datasetTypes=Default,StagedData,Live,Trended'));
        latestAssets.addAll(fetchAssets('Lens', 'lenses'));
        latestAssets.addAll(fetchAssets('Recipe', 'recipes'));
        latestAssets.addAll(fetchAssets('App', 'folders'));
        latestAssets.addAll(fetchAssets('Dataflow', 'dataflows'));

        System.debug('latestAssets ' + latestAssets);
        Database.executeBatch(new CRMAAssetSyncBatch(latestAssets));
    }

    // For fetching assests
    public static List<CRMA_Asset__c> fetchAssets(String assetType, String endpoint) {
        List<Map<String, Object>> allAssets = fetchAllPages(endpoint);
        List<CRMA_Asset__c> records = new List<CRMA_Asset__c>();

        DateTime thirtyDaysAgo = System.now().addDays(-30);

        for (Map<String, Object> asset : allAssets) {
            Map<String, Object> folder = asset.containsKey('folder') ? (Map<String, Object>)asset.get('folder') : null;
            Map<String, Object> lastModifiedBy = asset.containsKey('lastModifiedBy') ? (Map<String, Object>)asset.get('lastModifiedBy') : null;

            DateTime lastModifiedDate = asset.containsKey('lastModifiedDate') ? 
                DateTime.valueOfGmt(((String)asset.get('lastModifiedDate'))
                    .replace('T', ' ')
                    .replace('Z','')) 
                : null;

            Boolean usedInLast30Days = (lastModifiedDate != null && lastModifiedDate >= thirtyDaysAgo);

            records.add(new CRMA_Asset__c(
                Asset_Id__c = (String) asset.get('id'),
                Asset_Name__c = (String) asset.get('label'),
                Asset_Type__c = assetType,
                App_Name__c = folder != null && folder.containsKey('label') ? (String)folder.get('label') : '',
                Assets_Last_Modified_By__c = lastModifiedBy != null ? (String)lastModifiedBy.get('id') : null,
                Assets_Last_Modified_Date__c = lastModifiedDate,
                Used_In_Last_30_Days__c = usedInLast30Days,
                Is_Deleted__c = false,
                Date_Deleted__c = null
            ));
        }
        return records;
    }

    

    // Generic method to fetch ALL pages of assets
    public static List<Map<String, Object>> fetchAllPages(String endpoint) {
        Http http = new Http();
        List<Map<String, Object>> allAssets = new List<Map<String, Object>>();
        // String nextUrl = URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + API_VERSION + '/wave/' + endpoint;
        String nextUrl = NC + '/services/data/' + API_VERSION + '/wave/' + endpoint;

        while (nextUrl != null) {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(nextUrl);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');
            req.setTimeout(120000);

            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                // Safety check to avoid NullPointerException
                if(endpoint == 'dataflowJobs?pageSize=200') {
                    endpoint = 'dataflowJobs';
                }
                if(endpoint == 'datasets?datasetTypes=Default,StagedData,Live,Trended') {
                    endpoint = 'datasets';
                }
                List<Object> assets = (List<Object>) result.get(endpoint);
                if (assets == null) {
                    assets = new List<Object>();
                }
                
                for (Object a : assets) {
                    allAssets.add((Map<String, Object>) a);
                }

                // Handle pagination
                if (result.containsKey('nextPageUrl') && result.get('nextPageUrl') != null) {
                    // nextUrl = URL.getOrgDomainUrl().toExternalForm() + (String) result.get('nextPageUrl');
                    nextUrl = NC + (String) result.get('nextPageUrl');
                } else {
                    nextUrl = null;
                }
            } else {
                System.debug('Error fetching ' + endpoint + ': ' + res.getBody());
                nextUrl = null;
            }
        }

        System.debug('Total ' + endpoint + ' fetched: ' + allAssets.size());
        return allAssets;
    }

    public static void createDatasetWithData(String datasetName, String datasetLabel, String folderId, String batchType) {
        // Step 1: Create dataset container
        String datasetId = createDataset(datasetName, datasetLabel, folderId);
        // Step 2: Create CSV
        String csvContent = buildCsvFromAssets(batchType);
        
        // Step 3 : Create Insight for dataset
        String uploadId = createInsights(datasetName, csvContent, batchType, datasetLabel);

        // Step 4 : Check Insight status
        // checkInsightsStatus(uploadId, batchType);
    }

    // ---- Helper: Create dataset container ----
    public static String createDataset(String datasetName, String datasetLabel, String folderId) {
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + API_VERSION + '/wave/datasets');
        req.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/datasets');
        req.setMethod('POST');
        // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');

        Map<String, Object> body = new Map<String, Object>{
            'name' => datasetName,
            'label' => datasetLabel,
            'folder' => new Map<String, Object>{ 'id' => folderId }
        };
        req.setBody(JSON.serialize(body));

        HttpResponse res = http.send(req);
        if (res.getStatusCode() != 201) {
            throw new CalloutException('Dataset create failed: ' + res.getStatusCode() + ' - ' + res.getBody());
        }
        Map<String,Object> datasetJson = (Map<String,Object>)JSON.deserializeUntyped(res.getBody());
        String datasetId = (String)datasetJson.get('id');
        // updatedatsets(datasetId, datasetLabel);

        return datasetId;
    }

    // Dynamic CSV builder - Updated to NOT explode multivalue fields
    public static String buildCsvFromAssets(String batchType) {
        Map<String, Map<String, FieldConfig>> configs = getBatchTypeConfigs();
        Map<String, FieldConfig> config = configs.get(batchType);
        
        if (config == null) return null;
        
        String soqlQuery = buildSOQLQuery(batchType);
        List<SObject> records = Database.query(soqlQuery);
        
        // Build header
        List<String> headers = new List<String>();
        List<String> fieldOrder = new List<String>(config.keySet());
        
        for (String fieldApiName : fieldOrder) {
            FieldConfig fieldConfig = config.get(fieldApiName);
            headers.add(fieldConfig.fieldName);
        }
        
        String csvHeader = String.join(headers, ',') + '\n';
        
        // Build rows WITHOUT multivalue explosion
        List<String> rows = new List<String>();
        for (SObject record : records) {
            List<String> values = new List<String>();
            
            for (String fieldApiName : fieldOrder) {
                FieldConfig fieldConfig = config.get(fieldApiName);
                Object fieldValue = record.get(fieldApiName);
                String formattedValue = formatFieldValue(fieldValue, fieldConfig);
                values.add(formattedValue);
            }
            
            rows.add(String.join(values, ','));
        }
        
        return csvHeader + String.join(rows, '\n');
    }


    // Method to explode multivalue fields into separate rows
    public static List<String> explodeMultivalueRecord(SObject record, List<String> fieldOrder, Map<String, FieldConfig> config) {
        List<String> explodedRows = new List<String>();
        
        // Find all multivalue fields and their values
        Map<String, List<String>> multivalueFields = new Map<String, List<String>>();
        Integer maxRows = 1;
        
        for (String fieldApiName : fieldOrder) {
            FieldConfig fieldConfig = config.get(fieldApiName);
            if (fieldConfig.isMultiValue) {
                Object fieldValue = record.get(fieldApiName);
                List<String> values = splitMultivalueField(fieldValue, fieldConfig.multiValueSeparator);
                multivalueFields.put(fieldApiName, values);
                if (values.size() > maxRows) {
                    maxRows = values.size();
                }
            }
        }
        
        // Create rows for each multivalue combination
        for (Integer i = 0; i < maxRows; i++) {
            List<String> values = new List<String>();
            
            for (String fieldApiName : fieldOrder) {
                FieldConfig fieldConfig = config.get(fieldApiName);
                String formattedValue;
                
                if (fieldConfig.isMultiValue) {
                    // Get the i-th value or empty if not available
                    List<String> mvValues = multivalueFields.get(fieldApiName);
                    if (mvValues != null && i < mvValues.size()) {
                        formattedValue = csvValue(mvValues[i].trim());
                    } else {
                        formattedValue = ''; // Empty for missing values
                    }
                } else {
                    // Regular field - same value for all rows
                    Object fieldValue = record.get(fieldApiName);
                    formattedValue = formatFieldValue(fieldValue, fieldConfig);
                }
                
                values.add(formattedValue);
            }
            
            explodedRows.add(String.join(values, ','));
        }
        
        return explodedRows;
    }

    // Helper method to split multivalue field
    public static List<String> splitMultivalueField(Object fieldValue, String separator) {
        List<String> values = new List<String>();
        
        if (fieldValue == null) {
            return values;
        }
        
        String strValue = String.valueOf(fieldValue).trim();
        if (String.isEmpty(strValue)) {
            return values;
        }
        
        // Split by separator and clean up values
        String[] splitValues = strValue.split(separator);
        for (String val : splitValues) {
            String cleanValue = val.trim();
            if (!String.isEmpty(cleanValue)) {
                values.add(cleanValue);
            }
        }
        
        return values;
    }


    // Helper method to safely format values for CSV
    public static String csvValue(Object val) {
        if (val == null) return '';
        String strVal = String.valueOf(val).trim();
        if (strVal.contains(',') || strVal.contains('"') || strVal.contains('\n')) {
            return '"' + strVal.replace('"', '""') + '"';
        }
        return strVal;
    }

    // Create Insights
    public static String createInsights(String dataSetName, String csv, String batchType, String datasetLabel) {
        String datasetAlias = dataSetName;
        String operation = 'Overwrite';
        if(batchType == 'job') {
            operation = 'Upsert';
        }
        Folder adminFolder = [
                    SELECT Id
                    FROM Folder
                    WHERE DeveloperName = 'Analytics_Administrative_Tools_by_Kyni'
                    LIMIT 1
                ];

        InsightsExternalData uploadJob = new InsightsExternalData();
        uploadJob.Format        = 'Csv';                  // Csv
        uploadJob.EdgemartAlias = datasetAlias;           // dataset API name (not Id)
        uploadJob.EdgemartLabel  = datasetLabel;           // dataset Label name (not Id)
        uploadJob.Operation     = operation;            // Overwrite / Append / Upsert
        uploadJob.Action        = 'None';                 // We'll upload first, process later
        uploadJob.EdgemartContainer = adminFolder.Id;

         // Add metadata to define field types
        String metadataJson = buildMetadataJson(batchType);
        if (metadataJson != null) {
            uploadJob.MetadataJson = Blob.valueOf(metadataJson);
        }
            
        Database.insert(uploadJob, false);

        System.debug('Upload Job Created: ' + uploadJob.Id);

        Blob csvBlob = Blob.valueOf(csv);

        InsightsExternalDataPart part = new InsightsExternalDataPart();
        part.InsightsExternalDataId = uploadJob.Id;   // link to the job above
        part.PartNumber = 1;
        part.DataFile   = csvBlob;
        Database.insert(part, false);

        System.debug('Uploaded Part: ' + part.Id);

        uploadJob.Action = 'Process';
        Database.SaveResult sr = Database.update(uploadJob, false); 
        if (sr.isSuccess()) {
            System.debug('Upload job updated successfully. Id: ' + sr.getId());
            checkInsightsStatus(sr.getId(), batchType);
        } else {
            for (Database.Error err : sr.getErrors()) {
                System.debug('Error updating upload job: ' + err.getMessage());
            }
        }

        System.debug('Triggered processing of dataset version.');
        return uploadJob.Id;         
        
    }


    // Check Insights
    @future(callout=true)
    public static void checkInsightsStatus(String uploadJobId,  String batchType) {
        InsightsExternalData jobCheck = [
            SELECT Id, Status, EdgemartAlias
            FROM InsightsExternalData
            WHERE Id = :uploadJobId
        ];

        HttpRequest req = new HttpRequest();
        req.setEndpoint(NC +
            '/services/data/v61.0/wave/datasets/' + jobCheck.EdgemartAlias);
        req.setMethod('GET');

        HttpResponse res = (new Http()).send(req);
        System.debug('res.getStatusCode() ' + res.getStatusCode());
        System.debug('Dataset Metadata: ' + res.getBody());

        if(batchType == 'recipe') {
            System.enqueueJob(new CRMAJobSyncQueueable());
        }
        if(batchType == 'job') {
            CRMAJobSyncBatch.deleteCRMAJobsRecords();
        }
        if(batchType == 'fieldAnalytics') {
            // System.enqueueJob(new RecipeDataflowRunner());
            System.enqueueJob(new CRMADataflowCopyAndCleanup());
            CRMAFieldAnalyzer.deleteFieldAnalyzerRecords();
        }


    }

    // Helper method to validate and throw exception on failure
    private static void validateDeleteResults(List<Database.DeleteResult> results, String objectName) {
        for (Database.DeleteResult res : results) {
            if (!res.isSuccess()) {
                for (Database.Error err : res.getErrors()) {
                    system.debug('Error deleting ' + objectName + ': ' + err);
                    // errorMessages.add(err.getMessage());
                }
            }
        }
    }

    // Dynamic field configuration class
    public class FieldConfig {
        public String fieldName;
        public String label;
        public String type; // 'Text', 'Numeric', 'Date', 'Boolean'
        public String format; // For date fields
        public Boolean isUniqueId;
        public Boolean isMultiValue; // For multivalue fields
        public String multiValueSeparator; // Separator for multivalue fields
        
        public FieldConfig(String fieldName, String label, String type, String format, Boolean isUniqueId) {
            this(fieldName, label, type, format, isUniqueId, false, null);
        }

        public FieldConfig(String fieldName, String label, String type, String format, Boolean isUniqueId, Boolean isMultiValue, String multiValueSeparator) {
            this.fieldName = fieldName;
            this.label = label;
            this.type = type;
            this.format = format;
            this.isUniqueId = isUniqueId;
            this.isMultiValue = isMultiValue != null ? isMultiValue : false;
            this.multiValueSeparator = multiValueSeparator != null ? multiValueSeparator : ';';
        }
    }

    // Updated configuration - Remove multivalue metadata since we're exploding rows
    public static Map<String, Map<String, FieldConfig>> getBatchTypeConfigs() {
        Map<String, Map<String, FieldConfig>> configs = new Map<String, Map<String, FieldConfig>>();
        
        // Assets configuration
        Map<String, FieldConfig> assetsConfig = new Map<String, FieldConfig>{
            'Asset_Id__c' => new FieldConfig('Asset_Id', 'Asset ID', 'Text', null, true),
            'Asset_Name__c' => new FieldConfig('Asset_Name', 'Asset Name', 'Text', null, false),
            'Asset_Type__c' => new FieldConfig('Asset_Type', 'Asset Type', 'Text', null, false),
            'App_Name__c' => new FieldConfig('App_Name', 'App Name', 'Text', null, false),
            'Is_Deleted__c' => new FieldConfig('Is_Deleted', 'Is Deleted', 'Text', null, false),
            'Assets_Last_Modified_By__c' => new FieldConfig('Assets_Last_Modified_By', 'Assets Last Modified By', 'Text', null, false),
            'Assets_Last_Modified_Date__c' => new FieldConfig('Assets_Last_Modified_Date', 'Assets Last Modified Date', 'Date', 'yyyy-MM-dd HH:mm:ss', false),
            'Used_In_Last_30_Days__c' => new FieldConfig('Used_In_Last_30_Days', 'Used In Last 30 Days', 'Text', null, false),
            'Date_Deleted__c' => new FieldConfig('Date_Deleted', 'Date Deleted', 'Date', 'yyyy-MM-dd HH:mm:ss', false)
        };
        
        // Recipe Configuration
        Map<String, FieldConfig> recipeConfig = new Map<String, FieldConfig>{
            'Recipe_Id__c' => new FieldConfig('Recipe_Id', 'Recipe ID', 'Text', null, true), // Back to unique ID
            'Recipe_Name__c' => new FieldConfig('Recipe_Name', 'Recipe Name', 'Text', null, false),
            'Schedule_Mode__c' => new FieldConfig('Schedule_Mode', 'Schedule Mode', 'Text', null, false),
            'Schedule_By__c' => new FieldConfig('Schedule_By', 'Schedule By', 'Text', null, false),
            'Start_At_Time__c' => new FieldConfig('Start_At_Time', 'Start At Time', 'Text', null, false),
            'Stop_Schedule_At_Specific_Time__c' => new FieldConfig('Stop_Schedule_At_Specific_Time', 'Stop Schedule At Specific Time', 'Text', null, false),
            'Stop_At_Time__c' => new FieldConfig('Stop_At_Time', 'Stop At Time', 'Text', null, false),
            'Run_Every__c' => new FieldConfig('Run_Every', 'Run Every', 'Text', null, false),
            'Days_Run_On__c' => new FieldConfig('Days_Run_On', 'Days Run On', 'Text', null, false),
            // Mark these as multivalue WITH metadata
            'Days_Run_On_MV__c' => new FieldConfig('Days_Run_On_MV', 'Days Run On MV', 'Text', null, false, true, ';'),
            'Specific_Dates__c' => new FieldConfig('Specific_Dates', 'Specific Dates', 'Text', null, false),
            'Specific_Dates_MV__c' => new FieldConfig('Specific_Dates_MV', 'Specific Dates MV', 'Text', null, false, true, ';'),
            'Relative_Date__c' => new FieldConfig('Relative_Date', 'Relative Date', 'Text', null, false),
            'Run_Schedule_After_ID__c' => new FieldConfig('Run_Schedule_After_ID', 'Run Schedule After ID', 'Text', null, false),
            'Run_Schedule_After_ID_MV__c' => new FieldConfig('Run_Schedule_After_ID_MV', 'Run Schedule After ID MV', 'Text', null, false, true, ';'),
            'Run_Schedule_After_Name__c' => new FieldConfig('Run_Schedule_After_Name', 'Run Schedule After Name', 'Text', null, false),
            'Run_Schedule_After_Name_MV__c' => new FieldConfig('Run_Schedule_After_Name_MV', 'Run Schedule After Name MV', 'Text', null, false, true, ';'),
            'Last_Updated__c' => new FieldConfig('Last_Updated', 'Last Updated', 'Date', 'yyyy-MM-dd HH:mm:ss', false),
            'Type__c' => new FieldConfig('Type', 'Type', 'Text', null, false),
            'Last_Update_Type__c' => new FieldConfig('Last_Update_Type', 'Last Update Type', 'Text', null, false),
            'Last_Updated_By_Id__c' => new FieldConfig('Last_Updated_By_Id', 'Last Updated By ID', 'Text', null, false),
            'Local_Connection_Syncs__c' => new FieldConfig('Local_Connection_Syncs', 'Local Connection Syncs', 'Text', null, false),
            'External_Connection_Syncs__c' => new FieldConfig('External_Connection_Syncs', 'External Connection Syncs', 'Text', null, false)
        };
        
        // Job configuration
        Map<String, FieldConfig> jobConfig = new Map<String, FieldConfig>{
            'Recipe_Id__c' => new FieldConfig('Recipe_Id', 'Recipe ID', 'Text', null, false),
            'Recipe_Name__c' => new FieldConfig('Recipe_Name', 'Recipe Name', 'Text', null, false),
            'Job_Id__c' => new FieldConfig('Job_Id', 'Job ID', 'Text', null, true),
            'Status__c' => new FieldConfig('Status', 'Status', 'Text', null, false),
            'Started__c' => new FieldConfig('Started', 'Started', 'Date', 'yyyy-MM-dd HH:mm:ss', false),
            'Duration_In_Minutes__c' => new FieldConfig('Duration_In_Minutes', 'Duration in Minutes', 'Numeric', null, false),
            'Wait_Time_In_Minutes__c' => new FieldConfig('Wait_Time_In_Minutes', 'Wait Time in Minutes', 'Numeric', null, false),
            'Origin__c' => new FieldConfig('Origin', 'Origin', 'Text', null, false)
        };
        
        // Field Inventory configuration - All fields
        Map<String, FieldConfig> fieldInventoryConfig = new Map<String, FieldConfig>{
            'Dataset_Human_Readable_Name__c' => new FieldConfig('Dataset_Human_Readable_Name', 'Dataset Human Readable Name', 'Text', null, false),
            'Dataset_API_Name__c' => new FieldConfig('Dataset_API_Name', 'Dataset API Name', 'Text', null, false),
            'Field_Human_Readable_Name__c' => new FieldConfig('Field_Human_Readable_Name', 'Field Human Readable Name', 'Text', null, false),
            'Field_API_Name__c' => new FieldConfig('Field_API_Name', 'Field API Name', 'Text', null, false),
            'Field_Type__c' => new FieldConfig('Field_Type', 'Field Type', 'Text', null, false),
            // 'Business_Description__c' => new FieldConfig('Business_Description', 'Business Description', 'Text', null, false),
            'Field_Deleted__c' => new FieldConfig('Field_Deleted', 'Field Deleted', 'Text', null, false),
            'Source_Object__c' => new FieldConfig('Source_Object', 'Source Object', 'Text', null, false),
            'Recipe_Human_Readable_Name__c' => new FieldConfig('Recipe_Human_Readable_Name', 'Recipe Human Readable Name', 'Text', null, false),
            'Recipe_API_Name__c' => new FieldConfig('Recipe_API_Name', 'Recipe API Name', 'Text', null, false),
            'Logic__c' => new FieldConfig('Logic', 'Logic', 'Text', null, false),
            'Derived_In_Object__c' => new FieldConfig('Derived_In_Object', 'Derived In Object', 'Text', null, false),
            'Last_Updated__c' => new FieldConfig('Last_Updated', 'Last Updated', 'Date', 'yyyy-MM-dd HH:mm:ss', false)
        };

        // Field Inventory Business Description configuration - Subset of fields
        Map<String, FieldConfig> fieldInventoryBusinessConfig = new Map<String, FieldConfig>{
            'Dataset_Human_Readable_Name__c' => new FieldConfig('Dataset_Human_Readable_Name', 'Dataset Human Readable Name', 'Text', null, false),
            'Dataset_API_Name__c' => new FieldConfig('Dataset_API_Name', 'Dataset API Name', 'Text', null, false),
            'Field_Human_Readable_Name__c' => new FieldConfig('Field_Human_Readable_Name', 'Field Human Readable Name', 'Text', null, false),
            'Field_API_Name__c' => new FieldConfig('Field_API_Name', 'Field API Name', 'Text', null, false),
            'Field_Type__c' => new FieldConfig('Field_Type', 'Field Type', 'Text', null, false),
            'Business_Description__c' => new FieldConfig('Business_Description', 'Business Description', 'Text', null, false),
            'Field_Deleted__c' => new FieldConfig('Field_Deleted', 'Field Deleted', 'Text', null, false)
        };

        // Field Analyzer configuration - All fields
        Map<String, FieldConfig> fieldAnalyzerConfig = new Map<String, FieldConfig>{
            'Dataset_Human_Readable_Name__c' => new FieldConfig('Dataset_Human_Readable_Name', 'Dataset Human Readable Name', 'Text', null, false),
            'Dataset_API_Name__c' => new FieldConfig('Dataset_API_Name', 'Dataset API Name', 'Text', null, false),
            'Field_Human_Readable_Name__c' => new FieldConfig('Field_Human_Readable_Name', 'Field Human Readable Name', 'Text', null, false),
            'Field_API_Name__c' => new FieldConfig('Field_API_Name', 'Field API Name', 'Text', null, false),
            'Asset_Human_Readable_Name__c' => new FieldConfig('Asset_Human_Readable_Name', 'Asset Human Readable Name', 'Text', null, false),
            'Asset_Unique_ID__c' => new FieldConfig('Asset_Unique_ID', 'Asset Unique ID', 'Text', null, false),
            'Asset_Type__c' => new FieldConfig('Asset_Type', 'Asset Type', 'Text', null, false)
        };
        
        configs.put('assets', assetsConfig);
        configs.put('recipe', recipeConfig);
        configs.put('job', jobConfig);
        configs.put('fieldInventory', fieldInventoryConfig);
        configs.put('fieldInventoryBusiness', fieldInventoryBusinessConfig);
        configs.put('fieldAnalytics', fieldAnalyzerConfig);
        
        return configs;
    }

    // Dynamic SOQL builder
    public static String buildSOQLQuery(String batchType) {
        Map<String, Map<String, FieldConfig>> configs = getBatchTypeConfigs();
        Map<String, FieldConfig> config = configs.get(batchType);
        
        if (config == null) return null;
        
        List<String> fields = new List<String>(config.keySet());
        String objectName = getObjectName(batchType);
        String whereClause = getWhereClause(batchType);
        
        String query = 'SELECT ' + String.join(fields, ', ') + ' FROM ' + objectName;
        if (String.isNotBlank(whereClause)) {
            query += ' WHERE ' + whereClause;
        }
        
        return query;
    }

    // Get object name based on batch type
    public static String getObjectName(String batchType) {
        switch on batchType {
            when 'assets' { return 'CRMA_Asset__c'; }
            when 'recipe' { return 'CRMA_Recipe__c'; }
            when 'job' { return 'CRMA_Job__c'; }
            when 'fieldInventory' { return 'CRMA_Dataset_Field_Inventory__c'; }
            when 'fieldInventoryBusiness' { return 'CRMA_Dataset_Field_Inventory__c'; }
            when 'fieldAnalytics' { return 'CRMA_Field_Analyzer__c'; }
            when else { return null; }
        }
    }

    // Get where clause based on batch type
    public static String getWhereClause(String batchType) {
        switch on batchType {
            when 'job' {
                return 'CreatedDate = TODAY order by Started__c desc';
            }
            when else { return null; }
        }
    }

    // Updated formatFieldValue to handle multivalue fields properly
    public static String formatFieldValue(Object fieldValue, FieldConfig config) {
        if (fieldValue == null) {
            switch on config.type {
                when 'Numeric' { return '0'; }
                when 'Date' { return ''; }
                when else { return ''; }
            }
        }
        
        switch on config.type {
            when 'Date' {
                if (fieldValue instanceof DateTime) {
                    return csvValue(((DateTime) fieldValue).format('yyyy-MM-dd HH:mm:ss'));
                } else if (fieldValue instanceof Date) {
                    return csvValue(((Date) fieldValue).format());
                }
                return csvValue(String.valueOf(fieldValue));
            }
            when 'Numeric' {
                if (fieldValue instanceof Boolean) {
                    return ((Boolean) fieldValue) ? '1' : '0';
                }
                if (fieldValue instanceof Decimal || fieldValue instanceof Double) {
                    return String.valueOf(fieldValue);
                }
                if (fieldValue instanceof Integer || fieldValue instanceof Long) {
                    return String.valueOf(fieldValue);
                }
                try {
                    Decimal numValue = Decimal.valueOf(String.valueOf(fieldValue));
                    return String.valueOf(numValue);
                } catch (Exception e) {
                    return '0';
                }
            }
            when 'Boolean' {
                if (fieldValue instanceof Boolean) {
                    return csvValue(String.valueOf(fieldValue));
                }
                return csvValue('false');
            }
            when else {
                if (fieldValue instanceof Boolean) {
                    return csvValue(String.valueOf(fieldValue));
                }
                
                // Handle multivalue fields - keep them as semicolon-separated values
                if (config.isMultiValue && fieldValue != null) {
                    String strValue = String.valueOf(fieldValue).trim();
                    // Clean up the multivalue string and ensure proper formatting
                    // Replace any multiple spaces or semicolons with single semicolon
                    strValue = strValue.replaceAll('\\s*;\\s*', ';').trim();
                    return csvValue(strValue);
                }
                
                return csvValue(String.valueOf(fieldValue));
            }
        }
    }

    // Dynamic metadata JSON builder
    public static String buildMetadataJson(String batchType) {
        Map<String, Map<String, FieldConfig>> configs = getBatchTypeConfigs();
        Map<String, FieldConfig> config = configs.get(batchType);
        
        if (config == null) return null;
        
        Map<String, Object> metadata = new Map<String, Object>();
        
        // File format
        Map<String, Object> fileFormat = new Map<String, Object>{
            'charsetName' => 'UTF-8',
            'fieldsDelimitedBy' => ',',
            'fieldsEnclosedBy' => '"',
            'linesTerminatedBy' => '\n'
        };
        
        // Build fields
        List<Map<String, Object>> fields = new List<Map<String, Object>>();
        
        for (String fieldApiName : config.keySet()) {
            FieldConfig fieldConfig = config.get(fieldApiName);
            
            Map<String, Object> fieldMeta = new Map<String, Object>{
                'name' => fieldConfig.fieldName,
                'fullyQualifiedName' => fieldConfig.fieldName,
                'label' => fieldConfig.label,
                'type' => fieldConfig.type,
                'isSystemField' => false
            };
            
            if (fieldConfig.isUniqueId != null && fieldConfig.isUniqueId) {
                fieldMeta.put('isUniqueId', true);
            }
            
            if (fieldConfig.format != null) {
                fieldMeta.put('format', fieldConfig.format);
            }
            
            // Add default value for numeric fields
            if (fieldConfig.type == 'Numeric') {
                fieldMeta.put('defaultValue', '0');
                fieldMeta.put('precision', 18);
                fieldMeta.put('scale', 2);
            }
            
            // Note: We don't add multivalue metadata since we're exploding rows
            if (fieldConfig.isMultiValue != null && fieldConfig.isMultiValue) {
                fieldMeta.put('isMultiValue', true);
                fieldMeta.put('multiValueSeparator', fieldConfig.multiValueSeparator);
            }
            
            fields.add(fieldMeta);
        }
        
        // Object definition
        Map<String, Object> objectDef = new Map<String, Object>{
            'connector' => 'API',
            'fullyQualifiedName' => batchType.capitalize(),
            'label' => batchType.capitalize(),
            'name' => batchType.capitalize(),
            'fields' => fields
        };
        
        List<Map<String, Object>> objects = new List<Map<String, Object>>{ objectDef };
        
        metadata.put('fileFormat', fileFormat);
        metadata.put('objects', objects);
        
        return JSON.serialize(metadata);
    }

    // Get List of Ids of dataset
    public static Map<String, List<String>> getDatasetIds() {
        List<Map<String, Object>> allDatasets = fetchAllPages('datasets?datasetTypes=Default,StagedData,Live,Trended');
        Map<String, List<String>> dataSetMap = new Map<String, List<String>>();
        if(!allDatasets.isEmpty()) {
            for (Map<String, Object> asset : allDatasets) {
                String datasetId = asset.containsKey('id') ? (String)asset.get('id') : null;
                String currentVersionId = asset.containsKey('currentVersionId') ? (String)asset.get('currentVersionId') : null;
                String label = asset.containsKey('label') ? (String)asset.get('label') : null;
                String name = asset.containsKey('name') ? (String)asset.get('name') : null;
                if(datasetId != null && currentVersionId != null) {
                    List<String> dataSetDeatils = new List<String>();
                    dataSetDeatils.add(currentVersionId);
                    dataSetDeatils.add(name);
                    dataSetDeatils.add(label);
                    dataSetMap.put(datasetId, dataSetDeatils);
                }
            }
        }
        return dataSetMap;
    }

    // Get the xmdMain of each dataset
    public static List<CRMA_Dataset_Field_Inventory__c> getXmdMain(String datasetId, String currentVersionId, String datasetName, String datasetLabel) {
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + '/services/data/' 
        //     + API_VERSION + '/wave/datasets/' + datasetId + '/versions/' + currentVersionId);
        req.setEndpoint(NC + '/services/data/' 
            + API_VERSION + '/wave/datasets/' + datasetId + '/versions/' + currentVersionId);
        req.setMethod('GET');
        // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');
        
        HttpResponse res = http.send(req);
        if (res.getStatusCode() != 200) {
            throw new CalloutException('getCurrentVersionUrl method: ' 
                + res.getStatusCode() + ' - ' + res.getBody());
        }

        Map<String,Object> datasetJson = (Map<String,Object>) JSON.deserializeUntyped(res.getBody());
        Map<String,Object> xmdMain = datasetJson.containsKey('xmdMain') 
            ? (Map<String,Object>) datasetJson.get('xmdMain') : null;

        List<CRMA_Dataset_Field_Inventory__c> records = new List<CRMA_Dataset_Field_Inventory__c>();

        if (xmdMain != null) {
            Map<String, Object> datasetSection = (Map<String, Object>)xmdMain.get('dataset');
            String connector  =  datasetSection.containsKey('connector') ? (String) datasetSection.get('connector') : null;
            String csvFileName  = '';
            if(connector == 'CSV') {
                csvFileName  =  datasetSection.containsKey('fullyQualifiedName') ? (String) datasetSection.get('fullyQualifiedName') : null;
                // datasetLabel = csvFileName;
            }
            // Define sections and their types 
            List<String> sections = new List<String>{'dimensions','dates','derivedDimensions','derivedMeasures', 'measures', 'dimensionsMV'};
            List<String> types    = new List<String>{'Dimensions','DateTime','Derived Dimensions','Derived Measures', 'Measures', 'Dimensions MV'};

            for (Integer i = 0; i < sections.size(); i++) {
                String section = sections[i];
                String type    = types[i];

                records.addAll(
                    buildFieldInventory(
                        (List<Object>) xmdMain.get(section),
                        datasetName,
                        datasetLabel,
                        type,
                        datasetId,
                        csvFileName
                    )
                );
            }
        }

        return records;
    }

    @TestVisible
    private static List<CRMA_Dataset_Field_Inventory__c> buildFieldInventory(
        List<Object> fields,
        String datasetName,
        String datasetLabel,
        String fieldType,
        String datasetId,
        String csvFileName
    ) {
        List<CRMA_Dataset_Field_Inventory__c> results = new List<CRMA_Dataset_Field_Inventory__c>();

        if (fields == null || fields.isEmpty()) {
            return results;
        }

        Boolean hasCsv = String.isNotBlank(csvFileName);
        List<String> timeSuffixes = new List<String>{
            '_Year', '_Quarter', '_Month', '_Week', '_Day', '_Hour', '_Minute', '_Second'
        };

        for (Object f : fields) {
            Map<String, Object> fm = (Map<String, Object>) f;

            // Determine the correct field API name
            String fieldApi;
            if (fieldType == 'DateTime' && fm.containsKey('fields')) {
                Map<String, Object> fieldsDates = (Map<String, Object>) fm.get('fields');

                fieldApi = (String) fieldsDates.get('fullField');
                // fieldApi = (String) fm.get('fullField');
            } else {
                fieldApi = (String) fm.get('field');
            }

            String fieldLabel = (String) fm.get('label');

            // Skip unwanted time-grain fields for Dimensions
            if (fieldType == 'Dimensions' && fieldApi != null) {
                for (String suffix : timeSuffixes) {
                    if (fieldApi.containsIgnoreCase(suffix)) {
                        // Skip this field and go to next iteration
                        fieldApi = null;
                        break;
                    }
                }
                if (fieldApi == null) continue;
            }

            if (fieldType == 'Measures' && fieldApi != null) {
                // for (String suffix : timeSuffixes) {
                    if (fieldApi.containsIgnoreCase('_epoch')) {
                        // Skip this field and go to next iteration
                        fieldApi = null;
                        break;
                    }
                // }
                if (fieldApi == null) continue;
            }

            CRMA_Dataset_Field_Inventory__c record = new CRMA_Dataset_Field_Inventory__c(
                Dataset_Id__c                = datasetId,
                Dataset_API_Name__c          = datasetName,
                Dataset_Human_Readable_Name__c = datasetLabel,
                Field_API_Name__c            = fieldApi,
                Field_Human_Readable_Name__c = fieldLabel,
                Field_Type__c                = fieldType,
                Field_Deleted__c             = false,
                Business_Description__c      = '',
                Dataset_Unique_Key__c        = datasetName + '|' + fieldApi,
                Last_Updated__c = System.now()
            );

            if (hasCsv) {
                record.Recipe_API_Name__c = csvFileName;
                record.Recipe_Human_Readable_Name__c = csvFileName;
            }

            results.add(record);
        }

        return results;
    }



    // Get Recipe Url
    public static List<String> getRecipeUrl() {
        List<Map<String, Object>> allRecipe = fetchAllPages('recipes');
        // Map<String, List<String>> recipeMap = new Map<String, List<String>>();
        List<String> recipeDeatails = new List<String>();
        if(!allRecipe.isEmpty()) {
            for (Map<String, Object> asset : allRecipe) {
                String url = asset.containsKey('url') ? (String)asset.get('url') : null;
                if(url != null) {
                    recipeDeatails.add(url);
                }
            }
        }
        return recipeDeatails;
    }

    // Get Recipe Fields
    public static void getRecipesFields(String endpoint) {
        Map<String, String> recipeDetail = new Map<String, String>();
        List<CRMA_Dataset_Field_Inventory__c> records = new List<CRMA_Dataset_Field_Inventory__c>();
        if(endpoint != null) {
            Http http = new Http();

            HttpRequest req = new HttpRequest();
            // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + endpoint);
            req.setEndpoint(NC + endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Accept', 'application/json');

            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                // CRMA_Dataset_Field_Inventory__c rec = new CRMA_Dataset_Field_Inventory__c();
                Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                Map<String, Object> recipeDefinition = result.containsKey('recipeDefinition') ? (Map<String, Object>) result.get('recipeDefinition') : null;
                if(recipeDefinition != null) {
                    String label = result.containsKey('label') ? (String) result.get('label') : null;
                    String name = result.containsKey('name') ? (String) result.get('name') : null;
                    String recipeId = result.containsKey('id') ? (String) result.get('id') : null;
                    processRecipe(recipeDefinition, label, name, recipeId);
                }
            } else {
                System.debug('Error fetching ' + endpoint + ': ' + res.getBody());
            }
        }
        // return records;
    }

    public static void processRecipe(Map<String, Object> recipe , String recipeApiName, String recipeLabel, String recipeId) {
        
        // Parse the recipe JSON
        Map<String, Object> nodes = (Map<String, Object>) recipe.get('nodes');
        
        // Map to store dataset fields: datasetName -> Set of field API names
        Map<String, Set<String>> datasetFieldsMap = new Map<String, Set<String>>();
        
        // Iterate through all nodes to find dataset loads
        for (String nodeKey : nodes.keySet()) {
            Map<String, Object> node = (Map<String, Object>) nodes.get(nodeKey);
            String action = (String) node.get('action');
            
            // Process only 'load' actions
            if (action == 'load') {
                Map<String, Object> parameters = (Map<String, Object>) node.get('parameters');
                
                if (parameters != null) {
                    Map<String, Object> dataset = (Map<String, Object>) parameters.get('dataset');
                    
                    if (dataset != null) {
                        String datasetType = (String) dataset.get('type');
                        
                        // Only process analytics datasets (not connected datasets from Salesforce objects)
                        if (datasetType == 'analyticsDataset') {
                            String datasetName = (String) dataset.get('name');
                            List<Object> fields = (List<Object>) parameters.get('fields');
                            
                            if (datasetName != null && fields != null) {
                                if (!datasetFieldsMap.containsKey(datasetName)) {
                                    datasetFieldsMap.put(datasetName, new Set<String>());
                                }
                                
                                // Add all field names to the set
                                for (Object fieldObj : fields) {
                                    String fieldName = (String) fieldObj;
                                    datasetFieldsMap.get(datasetName).add(fieldName);
                                }
                            }
                        }
                    }
                }
            }
        }
        
        // Now update the inventory records
        if (!datasetFieldsMap.isEmpty()) {
            updateFieldInventory(datasetFieldsMap, recipeApiName, recipeLabel);
        }
    }

     // Method to update field inventory records
    private static void updateFieldInventory(
        Map<String, Set<String>> datasetFieldsMap, 
        String recipeApiName, 
        String recipeLabel
    ) {
        
        List<CRMA_Dataset_Field_Inventory__c> recordsToUpdate = new List<CRMA_Dataset_Field_Inventory__c>();
        
        // Build the query to fetch matching records
        Set<String> datasetNames = datasetFieldsMap.keySet();
        
        List<CRMA_Dataset_Field_Inventory__c> existingRecords = [
            SELECT Id, Dataset_API_Name__c, Field_API_Name__c, 
                   Recipe_API_Name__c, Recipe_Human_Readable_Name__c
            FROM CRMA_Dataset_Field_Inventory__c
            WHERE Dataset_API_Name__c IN :datasetNames
            AND Field_Deleted__c = false
        ];
        
        // Update matching records
        for (CRMA_Dataset_Field_Inventory__c rec : existingRecords) {
            String datasetName = rec.Dataset_API_Name__c;
            String fieldName = rec.Field_API_Name__c;
            
            if (datasetFieldsMap.containsKey(datasetName)) {
                Set<String> fieldsInRecipe = datasetFieldsMap.get(datasetName);
                
                if (fieldsInRecipe.contains(fieldName)) {
                    rec.Recipe_API_Name__c = recipeApiName;
                    rec.Recipe_Human_Readable_Name__c = recipeLabel;
                    recordsToUpdate.add(rec);
                }
            }
        }
        
        // Perform update
        if (!recordsToUpdate.isEmpty()) {
            Database.update(recordsToUpdate, false);
        }
    }

    public static String getFieldType(String sObjectName, String fieldName) {
        try {
            // Get sObject describe
            Schema.SObjectType objType = Schema.getGlobalDescribe().get(sObjectName);
            if (objType == null) {
                return 'Invalid SObject Name: ' + sObjectName;
            }
            
            // Get field map
            Map<String, Schema.SObjectField> fieldsMap = objType.getDescribe().fields.getMap();
            
            // Check if field exists
            if (!fieldsMap.containsKey(fieldName)) {
                return 'Invalid Field Name: ' + fieldName + ' for ' + sObjectName;
            }
            
            // Get field describe and return its type
            Schema.DescribeFieldResult fieldDescribe = fieldsMap.get(fieldName).getDescribe();
            String fieldType = String.valueOf(fieldDescribe.getType());
            String fieldTypeForFormula = '';
            if(fieldType == 'STRING' || fieldType == 'BOOLEAN' || fieldType == 'REFERENCE' || fieldType == 'ID' || fieldType == 'EMAIL' || fieldType == 'PHONE' || fieldType == 'TEXTAREA' || fieldType == 'URL' || fieldType == 'WEBSITE' || fieldType == 'PICKLIST') { 
                fieldTypeForFormula = 'Dimensions';
            }else if(fieldType == 'CURRENCY' || fieldType == 'DOUBLE' || fieldType == 'INT' || fieldType == 'INTEGER' || fieldType == 'PERCENT') { 
                fieldTypeForFormula = 'Measures';
            }else if(fieldType == 'multipicklist') {
                fieldTypeForFormula = 'Dimensions MV';
            }else if(fieldType == 'DATETIME' || fieldType == 'DATE') { 
                fieldTypeForFormula = 'DateTime';
            }
            return fieldTypeForFormula;
        } catch (Exception e) {
            return 'Error: ' + e.getMessage();
        }
    }
    
}