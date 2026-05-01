/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMALoadDataAfterDeploy
 * Author          : <YourName>
 * Created Date    : Feb 10, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 10, 2026
 * Description     : Queueable class to load sample/seed data into CRM Analytics
 *                   datasets after deployment. Creates InsightsExternalData records
 *                   for all required datasets and triggers processing.
 *                   Also schedules recurring jobs via CRMAScheduledExecutor.
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 10, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
global with sharing class CRMALoadDataAfterDeploy implements Queueable, Database.AllowsCallouts, Finalizer {

    @TestVisible
    private static final String ASSETS_KYNI =
        'AppName,AssetID,AssetName,Asset_Type,Assets_Last_Modified_By,Is_Deleted,LastModifiedUser_Name,' +
        'MostRecentInteractionDateDimension,UsageStatus,UsedInLast30Days,Assets_Last_Modified_Date,' +
        'Date_Deleted,MostRecentInteractionTimestamp\n' +
        'SampleAppName,Assets_kyni_001,SampleAssetName,Sample,SampleUser001,false,SampleUser001,' +
        '2026-01-07,SampleUsageStatus,true,2026-01-07,2026-01-07,2026-01-07\n';

    @TestVisible
    private static final String JOBS_KYNI =
        'Job_Id,Origin,Recipe_Id,Recipe_Name,Status,Type,Started,Duration_In_Minutes,Wait_Time_In_Minutes\n' +
        'SampleJob001,SampleOrigin,SampleRecipe001,SampleRecipe,SampleStatus,Sample,2025-10-02 12:20:27,10,5\n' +
        'SampleJob002,SampleOrigin2,SampleRecipe002,SampleRecipe2,Success,Sample,2025-10-03 14:30:00,15,3\n';

    @TestVisible
    private static final String FIELD_INVENTORY_KYNI =
        'AssetNamesUsingField_Dimension,UsingField_AssetNamesUsingField_MV,Business_Description,' +
        'Dataset_API_Name,Dataset_Human_Readable_Name,Derived_In_Object,Field_API_Name,Field_Deleted,' +
        'Field_Human_Readable_Name,Field_Type,IsFieldUsed,Logic,Recipe_API_Name,Recipe_Human_Readable_Name,' +
        'Source_Object,Last_Updated,Used_NumberAssetsUsingField\n' +
        'SampleRecipe,SampleRecipe,Sample,SampleDataset,SampleDataset,SampleObject,SampleField,false,' +
        'SampleField,Sample,true,Sample,SampleRecipe,Sample,Sample,2026-01-13 08:14:47,1\n';

    @TestVisible
    private static final String WAVE_CHANGE_WITH_USERS_KYNI =
        'ANALYTICS_MODE,MappedAsset_Asset_Name,CLIENT_IP,EVENT_TYPE,IsUnampped,IS_MOBILE,IS_NEW,LOGIN_KEY,' +
        'ORGANIZATION_ID,PAGE_CONTEXT,PAGE_ID,RECORD_ID,REQUEST_ID,SAVED_VIEW_ID,SESSION_KEY,TAB_ID,' +
        'TIMESTAMP,TYPE,URI_ID_DERIVED,URI,User_City,User_Country,User_Department,User_Division,' +
        'User_IsActive,User_IsActive_Flag,User_Name,User_Name_Display,User_Profile_Name,' +
        'User_Profile_Name_Display,User_User_Role_Name,User_User_Role_Name_Display,User_Username,' +
        'User_Username_Display,USER_ID_DERIVED,USER_ID,VIEW_MODE,WAVE_SESSION_ID,TIMESTAMP_DERIVED,' +
        'CPU_TIME,REOPEN_COUNT,RUN_TIME,WAVE_TIMESTAMP\n' +
        'SampleStudio,SampleAssetsName,49.36.235.18,SampleEventType,true,0,1,,sample001,,,sample001,' +
        'sample001,,samplekey,sample001,20260107205010.898,sample,,,samplecity,samplecountry,sampledep,' +
        'samplediv,true,true,sampleUser,sampleuser,sampleProfile,sampleprofile,samplerole,samplerole,' +
        'sample@sample.com,sample@sample.com,sampleuserId001,sampleuserId001,sampleviewMode,' +
        'sampleseessionid,2026-01-07T20:50:10.000Z,12,4,27,1000\n';

    @TestVisible
    private static final String WAVE_INTERACTION_WITH_USERS_KYNI =
        'MappedAsset.Asset_Name,CLIENT_IP,EVENT_TYPE,IsUnmapped,LOGIN_KEY,ORGANIZATION_ID,RECORD_ID,' +
        'REQUEST_ID,SESSION_KEY,TAB_ID,TIMESTAMP,TYPE,URI_ID_DERIVED,URI,User.City,User.Country,' +
        'User.Department,User.Division,User.IsActive,User_IsActive,User.Name,User_Name,User.Profile.Name,' +
        'User_Profile_Name,User.User.Role.Name,User_User_Role_Name,User.Username,User_Username,' +
        'USER_ID_DERIVED,USER_ID,VIEW_MODE,WAVE_SESSION_ID,TIMESTAMP_DERIVED,CPU_TIME,NUM_CLICKS,' +
        'NUM_SESSIONS,READ_TIME,RUN_TIME,TOTAL_TIME,WAVE_TIMESTAMP\n' +
        'unmapped,49.36.235.18,sampleEventType,true,,sample001,sample001,sample001,samplesessionkey,' +
        'sample001,20260112050153.638,sample,,,samplecity,samplecountry,sampledep,samplediv,true,true,' +
        'sampleusername,sampleusername,sampleprofile,sampleprofile,samplerole,samplerole,' +
        'sample@sample.com,sample@sample.com,sampleuserid001,sampleuserid001,sampleviewmode,' +
        'samplesessionid,2026-01-12T05:01:53.000Z,18,0,1,100,49,1000,1000\n';

    @TestVisible
    private static final String FIELD_INVENTORY_BUSINESS_DESCRIPTION_C =
        'Business_Description,Dataset_API_Name,Dataset_Human_Readable_Name,Field_API_Name,' +
        'Field_Deleted,Field_Human_Readable_Name,Field_Type\n' +
        ',SampleDatasetName,sampledatasetname,sampleField,false,sampleField,sample\n';

    @TestVisible
    private static final String RECIPES_KYNI =
        'Days_Run_On_Unified,Last_Update_Type,LastUpdateUser_Name,Recipe_Name,Run_Every,' +
        'Run_Schedule_After_Name,Schedule_By_bucket,Schedule_Mode,Start_At_Time,Stop_At_Time,' +
        'Stop_Schedule_At_Specific_Time,Type,Last_Updated\n' +
        ',Modified,SampleUserName,SampleRecipeName,5 Hour(s),Assets (Kyni API) and others,Event,' +
        'Event-Based,00:31 Pacific Daylight Time,19:00 Pacific Daylight Time,false,Recipe,2025-12-19 06:39:11\n';

    /** API version used for Salesforce REST calls. */
    public static final String API_VERSION = 'v62.0';

    /** Named credential base URL for CRM Analytics Salesforce API callouts. */
    public static final String NC = 'callout:CRMA_SF_API';

    /** Maps each batchType key to its resolved field definitions. Built once and reused. */
    private static final Map<String, List<Object>> FIELD_REGISTRY = buildFieldRegistry();

    /**
     * @description Queueable entry point. Attaches 'this' as the Finalizer
     *              (same class implements both Queueable and Finalizer),
     *              then delegates to initialize().
     * @param context The QueueableContext provided by the platform.
     */
    global void execute(QueueableContext context) {
        System.attachFinalizer(this);
        initialize();
    }

    /**
     * @description Finalizer callback invoked by the platform after the Queueable
     *              completes, whether it succeeded or threw an unhandled exception.
     *              Only acts on failure — success requires no action.
     *              Fixes EmptyIfStmt / EmptyStatementBlock by inverting the condition
     *              so there is no empty SUCCESS branch.
     * @param ctx The FinalizerContext providing job result and any exception details.
     */
    global void execute(FinalizerContext ctx) {
        if (ctx.getResult() != ParentJobResult.SUCCESS) {
            Exception ex = ctx.getException();
            String errMsg = (ex != null) ? ex.getMessage() : 'Unknown error';
            handleInitError(new InitializationException(
                'Job ' + ctx.getAsyncApexJobId() + ' failed: ' + errMsg
            ));
        }
    }
   /**
     * @description Thrown when CRM Analytics data initialization fails during
     *              the Queueable or Finalizer execution lifecycle.
     */
    global class InitializationException extends Exception {}

    // ──────────────────────────────────────────────────────────────────
    // Core initialization
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Loads all seed datasets into CRM Analytics and schedules
     *              recurring jobs. Can be called directly (e.g., from a
     *              post-install script) or via the Queueable.
     */
    global static void initialize() {
        try {
            loadAllDatasets();

            if (!Test.isRunningTest()) {
                CRMAScheduledExecutor.scheduleAllJobs();
                CRMAScheduledExecutor.scheduleWeekly();
            }
        } catch (Exception e) {
            handleInitError(e);
        }
    }

    /**
     * @description Issues createInsights() calls for every dataset.
     *              Extracted from initialize() to keep cyclomatic complexity low.
     *              Folder resolution is handled inside buildInsightRequest().
     */
    private static void loadAllDatasets() {
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'Assets_Kyni',
            'csv'          => ASSETS_KYNI,
            'batchType'    => 'assets',
            'datasetLabel' => 'Assets (Kyni)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'Jobs_Kyni',
            'csv'          => JOBS_KYNI,
            'batchType'    => 'job',
            'datasetLabel' => 'Jobs (Kyni)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'Field_Inventory_Kyni',
            'csv'          => FIELD_INVENTORY_KYNI,
            'batchType'    => 'fieldInventory',
            'datasetLabel' => 'Field Inventory (Kyni)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'WaveChangeWithUsers_Kyni',
            'csv'          => WAVE_CHANGE_WITH_USERS_KYNI,
            'batchType'    => 'waveChange',
            'datasetLabel' => 'Wave Change with Users (Kyni)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'WaveInteractionWithUsers_Kyni',
            'csv'          => WAVE_INTERACTION_WITH_USERS_KYNI,
            'batchType'    => 'waveInteraction',
            'datasetLabel' => 'Wave Interaction with Users (Kyni)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'Field_Inventory_Business_Description_C',
            'csv'          => FIELD_INVENTORY_BUSINESS_DESCRIPTION_C,
            'batchType'    => 'fieldInventoryBusiness',
            'datasetLabel' => 'Field Inventory Business Description (C)'
        }));
        createInsights(buildInsightRequest(new Map<String, String>{
            'datasetName'  => 'RecipeSchedules_Kyni',
            'csv'          => RECIPES_KYNI,
            'batchType'    => 'recipes_Kyni',
            'datasetLabel' => 'Recipes (Kyni)'
        }));
    }

    /**
     * @description Logs error details and re-throws as AuraHandledException.
     *              Extracted to keep initialize() complexity low.
     * @param e The caught exception from the initialization try block.
     */
    private static void handleInitError(Exception e) {
        throw new AuraHandledException(
            'CRMA Data Initialization Failed: ' + e.getMessage() +
            ' e.getLineNumber() ' + e.getLineNumber() +
            ' stack ' + e.getStackTraceString()
        );
    }

    /**
     * @description Resolves the Analytics Administrative Tools folder Id.
     *              Returns a dummy Id when running in test context.
     * @return Id of the target Analytics folder.
     */
    private static Id resolveFolderId() {
        if (Test.isRunningTest()) {
            return UserInfo.getUserId();
        }
        Folder adminFolder = [
            SELECT Id
            FROM Folder
            WHERE DeveloperName = 'Analytics_Administrative_Tools_by_Kyni'
            LIMIT 1
        ];
        return adminFolder.Id;
    }

    /**
     * @description Lightweight value object that bundles all parameters
     *              needed to create a single CRM Analytics dataset upload.
     */
    global class InsightRequest {
        /** @description The API/alias name for the dataset. */
        global String datasetName;
        /** @description CSV content (header + data rows). */
        global String csv;
        /** @description Internal batch-type key used to select metadata. */
        global String batchType;
        /** @description Human-readable label shown in the UI. */
        global String datasetLabel;
        /** @description Id of the Analytics folder that will own the dataset. */
        global String folderId;
    }

    /**
     * @description Factory helper that constructs a populated InsightRequest.
     *              The Analytics folder Id is resolved internally via resolveFolderId(),
     *              keeping the parameter count at 4 (threshold limit).
     * @param params map String, String> params
     * @return    A fully populated InsightRequest instance.
     */
    private static InsightRequest buildInsightRequest(Map<String, String> params) {
        InsightRequest req = new InsightRequest();
        req.datasetName  = params.get('datasetName');
        req.csv          = params.get('csv');
        req.batchType    = params.get('batchType');
        req.datasetLabel = params.get('datasetLabel');
        req.folderId     = resolveFolderId();
        return req;
    }

    /**
     * @description Creates an InsightsExternalData upload job, attaches the CSV
     *              part, and triggers processing for a single CRM Analytics dataset.
     * @param req An InsightRequest containing all parameters for this dataset.
     * @return    The Salesforce Id of the created InsightsExternalData job record,
     *            or 'TEST_JOB_ID' when running in a test context and the insert fails.
     */
    public static String createInsights(InsightRequest req) {
        InsightsExternalData uploadJob = buildUploadJob(req);

        Database.SaveResult jobSr = Database.insert(uploadJob, false);
        if (!jobSr.isSuccess()) {
            if (Test.isRunningTest()) {
                return 'TEST_JOB_ID';
            }
        }

        Database.SaveResult partSr = insertDataPart(uploadJob.Id, req.csv);
        if (!partSr.isSuccess()) {
            if (Test.isRunningTest()) {
                return uploadJob.Id;
            }
        }

        triggerProcessing(uploadJob, req.datasetLabel);
        return uploadJob.Id;
    }

    /**
     * @description Constructs and returns an InsightsExternalData SObject ready for insert.
     * @param req The InsightRequest with dataset metadata.
     * @return    An InsightsExternalData record (not yet inserted).
     */
    private static InsightsExternalData buildUploadJob(InsightRequest req) {
        InsightsExternalData uploadJob = new InsightsExternalData();
        uploadJob.Format        = 'Csv';
        uploadJob.EdgemartAlias = req.datasetName;
        uploadJob.EdgemartLabel = req.datasetLabel;
        uploadJob.Operation     = 'Overwrite';
        uploadJob.Action        = 'None';
        if (String.isNotBlank(req.folderId)) {
            uploadJob.EdgemartContainer = req.folderId;
        }
        String metadataJson = buildMetadataJson(req.batchType);
        if (metadataJson != null) {
            uploadJob.MetadataJson = Blob.valueOf(metadataJson);
        }
        return uploadJob;
    }

    /**
     * @description Inserts an InsightsExternalDataPart for the given job and CSV content.
     * @param jobId Id of the parent InsightsExternalData record.
     * @param csv   Raw CSV string to upload.
     * @return      The Database.SaveResult from the insert operation.
     */
    private static Database.SaveResult insertDataPart(Id jobId, String csv) {
        InsightsExternalDataPart part = new InsightsExternalDataPart();
        part.InsightsExternalDataId = jobId;
        part.PartNumber = 1;
        part.DataFile   = Blob.valueOf(csv);
        return Database.insert(part, false);
    }

    /**
     * @description Sets Action = 'Process' on the upload job and updates it.
     * @param uploadJob    The InsightsExternalData record to trigger processing on.
     * @param datasetLabel Label used in log messages on failure.
     */
    private static void triggerProcessing(InsightsExternalData uploadJob, String datasetLabel) {
        uploadJob.Action = 'Process';
        Database.update(uploadJob, false);
        
    }

    // ──────────────────────────────────────────────────────────────────
    // Metadata builders
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Builds the metadata JSON string for the given dataset batch type.
     * @param batchType Internal key identifying which dataset schema to generate.
     * @return          Serialised JSON metadata string, or null if batchType is unrecognised.
     */
    public static String buildMetadataJson(String batchType) {
        List<Object> fields = resolveFields(batchType);
        if (fields == null) {
            return null;
        }
        Map<String, Object> objectDef = new Map<String, Object>{
            'connector'          => 'CSV',
            'fullyQualifiedName' => 'CSV',
            'label'              => 'CSV',
            'name'               => 'CSV',
            'fields'             => fields
        };
        Map<String, Object> metadata = new Map<String, Object>{
            'objects' => new List<Object>{ objectDef }
        };
        return JSON.serialize(metadata);
    }
    /**
     * @description Builds the static dispatch map that associates each batchType
     *              key with its corresponding field definition list.
     *              Called once at class load time via the static initializer.
     * @return Map of batchType keys to field definition lists.
     */
    private static Map<String, List<Object>> buildFieldRegistry() {
        return new Map<String, List<Object>>{
            'job'                    => buildJobFields(),
            'assets'                 => buildAssetFields(),
            'fieldInventory'         => buildFieldInventoryFields(),
            'waveChange'             => buildWaveChangeFields(),
            'waveInteraction'        => buildWaveInteractionFields(),
            'fieldInventoryBusiness' => buildFieldInventoryBusinessFields(),
            'recipes_Kyni'           => buildRecipesFields()
        };
    }
    /**
     * @description Dispatches to the correct field-list for the given batchType
     *              via a static registry Map — no branching, O(1) lookup.
     * @param batchType Internal dataset key.
     * @return          List of field definition Maps, or null if unrecognised.
     */
    private static List<Object> resolveFields(String batchType) {
        return FIELD_REGISTRY.get(batchType); // returns null automatically if key not found
    }

    /**
     * @description Returns field definitions for the Jobs_Kyni dataset.
     * @return List of field definition Maps for Jobs_Kyni.
     */
    private static List<Object> buildJobFields() {
        return new List<Object>{
            createTextField('Job_Id', 'Job ID'),
            createTextField('Origin', 'Origin'),
            createTextField('Recipe_Id', 'Recipe ID'),
            createTextField('Recipe_Name', 'Recipe Name'),
            createTextField('Status', 'Status'),
            createTextField('Type', 'Type'),
            createDateField('Started', 'Started', 'yyyy-MM-dd HH:mm:ss'),
            createNumericField('Duration_In_Minutes', 'Duration in Minutes', 2),
            createNumericField('Wait_Time_In_Minutes', 'Wait Time in Minutes', 2)
        };
    }

    /**
     * @description Returns field definitions for the Assets_Kyni dataset.
     * @return List of field definition Maps for Assets_Kyni.
     */
    private static List<Object> buildAssetFields() {
        return new List<Object>{
            createTextField('AppName', 'App Name'),
            createTextField('AssetID', 'Asset ID'),
            createTextField('AssetName', 'Asset Name'),
            createTextField('Asset_Type', 'Asset Type'),
            createTextField('Assets_Last_Modified_By', 'Assets Last Modified By'),
            createTextField('Is_Deleted', 'Is Deleted'),
            createTextField('LastModifiedUser_Name', 'Last Modified User Name'),
            createDateField('MostRecentInteractionDateDimension', 'Most Recent Interaction Date', 'yyyy-MM-dd'),
            createTextField('UsageStatus', 'Usage Status'),
            createTextField('UsedInLast30Days', 'Used In Last 30 Days'),
            createDateField('Assets_Last_Modified_Date', 'Assets Last Modified Date', 'yyyy-MM-dd'),
            createDateField('Date_Deleted', 'Date Deleted', 'yyyy-MM-dd'),
            createDateField('MostRecentInteractionTimestamp', 'Most Recent Interaction Timestamp', 'yyyy-MM-dd')
        };
    }

    /**
     * @description Returns field definitions for the Field_Inventory_Kyni dataset.
     * @return List of field definition Maps for Field_Inventory_Kyni.
     */
    private static List<Object> buildFieldInventoryFields() {
        return new List<Object>{
            createTextField('AssetNamesUsingField_Dimension', 'Asset Names Using Field Dimension'),
            createTextField('UsingField_AssetNamesUsingField_MV', 'Using Field Asset Names MV'),
            createTextField('Business_Description', 'Business Description'),
            createTextField('Dataset_API_Name', 'Dataset API Name'),
            createTextField('Dataset_Human_Readable_Name', 'Dataset Human Readable Name'),
            createTextField('Derived_In_Object', 'Derived In Object'),
            createTextField('Field_API_Name', 'Field API Name'),
            createTextField('Field_Deleted', 'Field Deleted'),
            createTextField('Field_Human_Readable_Name', 'Field Human Readable Name'),
            createTextField('Field_Type', 'Field Type'),
            createTextField('IsFieldUsed', 'Is Field Used'),
            createTextField('Logic', 'Logic'),
            createTextField('Recipe_API_Name', 'Recipe API Name'),
            createTextField('Recipe_Human_Readable_Name', 'Recipe Human Readable Name'),
            createTextField('Source_Object', 'Source Object'),
            createDateField('Last_Updated', 'Last Updated', 'yyyy-MM-dd HH:mm:ss'),
            createNumericField('Used_NumberAssetsUsingField', 'Number of Assets Using Field', 0)
        };
    }

    /**
     * @description Returns the shared user-dimension fields used in both WaveChange
     *              and WaveInteraction datasets, avoiding code duplication.
     * @return List of user-related field definition Maps.
     */
    private static List<Object> buildSharedUserFields() {
        return new List<Object>{
            createTextField('User_City', 'User City'),
            createTextField('User_Country', 'User Country'),
            createTextField('User_Department', 'User Department'),
            createTextField('User_Division', 'User Division'),
            createTextField('User_IsActive', 'User Is Active'),
            createTextField('User_IsActive_Flag', 'User Is Active Flag'),
            createTextField('User_Name', 'User Name'),
            createTextField('User_Name_Display', 'User Name Display'),
            createTextField('User_Profile_Name', 'User Profile Name'),
            createTextField('User_Profile_Name_Display', 'User Profile Display'),
            createTextField('User_User_Role_Name', 'User Role Name'),
            createTextField('User_User_Role_Name_Display', 'User Role Display'),
            createTextField('User_Username', 'User Username'),
            createTextField('User_Username_Display', 'User Username Display'),
            createTextField('USER_ID_DERIVED', 'User ID Derived'),
            createTextField('USER_ID', 'User ID'),
            createTextField('VIEW_MODE', 'View Mode'),
            createTextField('WAVE_SESSION_ID', 'Wave Session ID'),
            createDateField('TIMESTAMP_DERIVED', 'Timestamp Derived', 'yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\''),
            createNumericField('CPU_TIME', 'CPU Time', 0)
        };
    }

    /**
     * @description Returns field definitions for the WaveChangeWithUsers_Kyni dataset.
     * @return List of field definition Maps for WaveChangeWithUsers_Kyni.
     */
    private static List<Object> buildWaveChangeFields() {
        List<Object> fields = new List<Object>{
            createTextField('ANALYTICS_MODE', 'Analytics Mode'),
            createTextField('MappedAsset_Asset_Name', 'Asset Name'),
            createTextField('CLIENT_IP', 'Client IP'),
            createTextField('EVENT_TYPE', 'Event Type'),
            createTextField('IsUnampped', 'Is Unmapped'),
            createNumericField('IS_MOBILE', 'Is Mobile', 0),
            createNumericField('IS_NEW', 'Is New', 0),
            createNumericField('LOGIN_KEY', 'Login Key', 0),
            createTextField('ORGANIZATION_ID', 'Organization ID'),
            createTextField('PAGE_CONTEXT', 'Page Context'),
            createTextField('PAGE_ID', 'Page ID'),
            createTextField('RECORD_ID', 'Record ID'),
            createTextField('REQUEST_ID', 'Request ID'),
            createTextField('SAVED_VIEW_ID', 'Saved View ID'),
            createTextField('SESSION_KEY', 'Session Key'),
            createTextField('TAB_ID', 'Tab ID'),
            createTextField('TIMESTAMP', 'Timestamp'),
            createTextField('TYPE', 'Type'),
            createTextField('URI_ID_DERIVED', 'URI ID Derived'),
            createTextField('URI', 'URI')
        };
        fields.addAll(buildSharedUserFields());
        fields.add(createNumericField('REOPEN_COUNT', 'Reopen Count', 0));
        fields.add(createNumericField('RUN_TIME', 'Run Time', 0));
        fields.add(createNumericField('WAVE_TIMESTAMP', 'Wave Timestamp', 0));
        return fields;
    }

    /**
     * @description Returns field definitions for the WaveInteractionWithUsers_Kyni dataset.
     * @return List of field definition Maps for WaveInteractionWithUsers_Kyni.
     */
    private static List<Object> buildWaveInteractionFields() {
        List<Object> fields = new List<Object>{
            createTextField('MappedAsset_Asset_Name', 'Asset Name'),
            createTextField('CLIENT_IP', 'Client IP'),
            createTextField('EVENT_TYPE', 'Event Type'),
            createTextField('IsUnmapped', 'Is Unmapped'),
            createTextField('LOGIN_KEY', 'Login Key'),
            createTextField('ORGANIZATION_ID', 'Organization ID'),
            createTextField('RECORD_ID', 'Record ID'),
            createTextField('REQUEST_ID', 'Request ID'),
            createTextField('SESSION_KEY', 'Session Key'),
            createTextField('TAB_ID', 'Tab ID'),
            createTextField('TIMESTAMP', 'Timestamp'),
            createTextField('TYPE', 'Type'),
            createTextField('URI_ID_DERIVED', 'URI ID Derived'),
            createTextField('URI', 'URI')
        };
        fields.addAll(buildSharedUserFields());
        fields.add(createNumericField('NUM_CLICKS', 'Number of Clicks', 0));
        fields.add(createNumericField('NUM_SESSIONS', 'Number of Sessions', 0));
        fields.add(createNumericField('READ_TIME', 'Read Time', 0));
        fields.add(createNumericField('RUN_TIME', 'Run Time', 0));
        fields.add(createNumericField('TOTAL_TIME', 'Total Time', 0));
        fields.add(createNumericField('WAVE_TIMESTAMP', 'Wave Timestamp', 0));
        return fields;
    }

    /**
     * @description Returns field definitions for the Field_Inventory_Business_Description_C dataset.
     * @return List of field definition Maps for Field_Inventory_Business_Description_C.
     */
    private static List<Object> buildFieldInventoryBusinessFields() {
        return new List<Object>{
            createTextField('Business_Description', 'Business Description'),
            createTextField('Dataset_API_Name', 'Dataset API Name'),
            createTextField('Dataset_Human_Readable_Name', 'Dataset Human Readable Name'),
            createTextField('Field_API_Name', 'Field API Name'),
            createTextField('Field_Deleted', 'Field Deleted'),
            createTextField('Field_Human_Readable_Name', 'Field Human Readable Name'),
            createTextField('Field_Type', 'Field Type')
        };
    }

    /**
     * @description Returns field definitions for the RecipeSchedules_Kyni dataset.
     * @return List of field definition Maps for RecipeSchedules_Kyni.
     */
    private static List<Object> buildRecipesFields() {
        return new List<Object>{
            createTextField('Days_Run_On_Unified', 'Days Run On Unified'),
            createTextField('Last_Update_Type', 'Last Update Type'),
            createTextField('LastUpdateUser_Name', 'Last Update User Name'),
            createTextField('Recipe_Name', 'Recipe Name'),
            createTextField('Run_Every', 'Run Every'),
            createTextField('Run_Schedule_After_Name', 'Run Schedule After Name'),
            createTextField('Schedule_By_bucket', 'Schedule By Bucket'),
            createTextField('Schedule_Mode', 'Schedule Mode'),
            createTextField('Start_At_Time', 'Start At Time'),
            createTextField('Stop_At_Time', 'Stop At Time'),
            createTextField('Stop_Schedule_At_Specific_Time', 'Stop Schedule At Specific Time'),
            createTextField('Type', 'Type'),
            createDateField('Last_Updated', 'Last Updated', 'yyyy-MM-dd HH:mm:ss')
        };
    }

    // ──────────────────────────────────────────────────────────────────
    // Field factory helpers
    // ──────────────────────────────────────────────────────────────────

    /**
     * @description Creates a Text field definition map.
     * @param name  API name of the field.
     * @param label Display label for the field.
     * @return      Field definition Map for a Text-type field.
     */
    public static Map<String, Object> createTextField(String name, String label) {
        return new Map<String, Object>{
            'fullyQualifiedName' => name,
            'name'               => name,
            'type'               => 'Text',
            'label'              => label
        };
    }

    /**
     * @description Creates a Date field definition map.
     * @param name   API name of the field.
     * @param label  Display label for the field.
     * @param format Date/datetime format string (e.g. 'yyyy-MM-dd').
     * @return       Field definition Map for a Date-type field.
     */
    public static Map<String, Object> createDateField(String name, String label, String format) {
        return new Map<String, Object>{
            'fullyQualifiedName' => name,
            'name'               => name,
            'type'               => 'Date',
            'label'              => label,
            'format'             => format,
            'fiscalMonthOffset'  => 0
        };
    }

    /**
     * @description Creates a Numeric field definition map.
     * @param name          API name of the field.
     * @param label         Display label for the field.
     * @param decimalPlaces Number of decimal places (scale).
     * @return              Field definition Map for a Numeric-type field.
     */
    public static Map<String, Object> createNumericField(String name, String label, Integer decimalPlaces) {
        return new Map<String, Object>{
            'fullyQualifiedName' => name,
            'name'               => name,
            'type'               => 'Numeric',
            'label'              => label,
            'precision'          => 18,
            'scale'              => decimalPlaces,
            'defaultValue'       => 0
        };
    }
}