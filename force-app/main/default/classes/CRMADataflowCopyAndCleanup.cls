/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMADataflowCopyAndCleanup
 * Author          : <YourName>
 * Created Date    : Mar 16, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Mar 16, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Mar 16, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

global class CRMADataflowCopyAndCleanup implements Queueable, Database.AllowsCallouts {

    private static final String NC          = 'callout:CRMA_SF_API';
    private static final String API_VERSION = 'v62.0';

    // ── All 13 datasets — used ONLY on first run ──────────────────────────────
    global static final Map<String, String> DATASET_MAP = new Map<String, String>{
        'Assets_Kyni'                                   => 'Assets (Kyni)',
        'Jobs_Kyni'                                     => 'Jobs (Kyni)',
        'Field_Inventory_Kyni'                          => 'Field Inventory (Kyni)',
        'WaveChangeWithUsers_Kyni'                      => 'Wave Change with Users (Kyni)',
        'WaveInteractionWithUsers_Kyni'                 => 'Wave Interaction with Users (Kyni)',
        'Field_Inventory_Business_Description_C'        => 'Field Inventory Business Description (C)',
        'RecipeSchedules_Kyni'                          => 'Recipes (Kyni)',
        'Assets_Kyni_API'                               => 'Assets (Kyni API)',
        'Recipe_Schedules_Kyni_API'                     => 'Recipe Schedules (Kyni API)',
        'Job_History_Kyni_API'                          => 'Job History (Kyni API)',
        'Field_Inventory_Kyni_API'                      => 'Field Inventory (Kyni API)',
        'Field_Inventory_Business_Description_Kyni_API' => 'Field Inventory Business Description (Kyni API)',
        'Field_Analytics_Kyni_API'                      => 'Field Analytics (Kyni API)'
    };

    // ── Only these 6 datasets run on second run onwards ───────────────────────
    global static final Map<String, String> RECURRING_DATASET_MAP = new Map<String, String>{
        'Assets_Kyni_API'                               => 'Assets (Kyni API)',
        'Recipe_Schedules_Kyni_API'                     => 'Recipe Schedules (Kyni API)',
        'Job_History_Kyni_API'                          => 'Job History (Kyni API)',
        'Field_Inventory_Kyni_API'                      => 'Field Inventory (Kyni API)',
        'Field_Inventory_Business_Description_Kyni_API' => 'Field Inventory Business Description (Kyni API)',
        'Field_Analytics_Kyni_API'                      => 'Field Analytics (Kyni API)'
    };

    // ── Special record Name to track first run ────────────────────────────────
    private static final String FIRST_RUN_KEY = 'CRMA_First_Run_Done';

    global void execute(QueueableContext context) {

        List<CRMADataflowJobMonitor.MonitorArgs> toEnqueue =
            new List<CRMADataflowJobMonitor.MonitorArgs>();

        // ── Load all existing configs from Custom Object ───────────────────────
        // Map key = Name (sourceAlias), value = record
        Map<String, CRMA_Dataflow_Config__c> existingConfigs = loadExistingConfigs();

        // ── Detect first run by checking FIRST_RUN_KEY record ─────────────────
        Boolean isFirstRun     = !existingConfigs.containsKey(FIRST_RUN_KEY);
        Map<String, String> activeDatasetMap = isFirstRun ? DATASET_MAP : RECURRING_DATASET_MAP;

        System.debug(isFirstRun
            ? 'FIRST RUN — processing all 13 datasets.'
            : 'SUBSEQUENT RUN — processing 6 recurring datasets only.');

        // ── Collect new configs to save AFTER all callouts are done ──────────
        List<CRMA_Dataflow_Config__c> configsToSave =
            new List<CRMA_Dataflow_Config__c>();

        for (String sourceAlias : activeDatasetMap.keySet()) {

            String targetAlias = 'CrmaAnalytics__' + sourceAlias;
            String label       = activeDatasetMap.get(sourceAlias);
            String dataflowId;

            System.debug('Processing dataset: ' + sourceAlias);

            if (existingConfigs.containsKey(sourceAlias) &&
                String.isNotBlank(existingConfigs.get(sourceAlias).Dataflow_Id__c)) {

                // ── EXISTING: update the dataflow definition (PATCH) ──────────
                dataflowId = existingConfigs.get(sourceAlias).Dataflow_Id__c;
                System.debug('Reusing existing dataflow ID: ' + sourceAlias + ' → ' + dataflowId);

                Boolean updated = updateDataflow(dataflowId, sourceAlias, targetAlias, label);
                if (!updated) {
                    System.debug('Dataflow update failed for: ' + sourceAlias);
                    continue;
                }

            } else {

                // ── NEW: create dataflow via callout ──────────────────────────
                dataflowId = createDataflow(sourceAlias, targetAlias, label);
                System.debug('Created dataflowId ' + dataflowId);

                if (dataflowId == null) {
                    System.debug('Dataflow creation failed for: ' + sourceAlias);
                    continue;
                }

                // ── Collect to save after all callouts ────────────────────────
                // Name        = dataflowId  (always unique, always short Salesforce ID)
                // Dataflow_Id__c = sourceAlias (full alias stored here)
                configsToSave.add(new CRMA_Dataflow_Config__c(
                    Name           = sourceAlias,   // dataflow name
                    Dataflow_Id__c = dataflowId     // dataflow Id
                ));
            }

            // ── Run dataflow job ──────────────────────────────────────────────
            String jobId = runDataflow(dataflowId);

            if (jobId != null) {
                toEnqueue.add(
                    new CRMADataflowJobMonitor.MonitorArgs(jobId, dataflowId, sourceAlias)
                );
            }
        }

        // ── ALL callouts done — now safe to do DML ────────────────────────────
        if (!Test.isRunningTest()) {

            // Save newly created dataflow configs
            if (!configsToSave.isEmpty()) {
                try {
                    insert configsToSave;
                    System.debug('Saved ' + configsToSave.size() + ' new dataflow config(s).');
                } catch (Exception e) {
                    System.debug('Error saving dataflow configs: ' + e.getMessage());
                }
            }

            // ── Mark first run as complete AFTER saving configs ───────────────
            if (isFirstRun) {
                try {
                    insert new CRMA_Dataflow_Config__c(
                        Name           = FIRST_RUN_KEY,
                        Dataflow_Id__c = 'COMPLETED'
                    );
                    System.debug('First run flag saved successfully.');
                } catch (Exception e) {
                    System.debug('Error saving first run flag: ' + e.getMessage());
                }
            }
        }

        // ── Schedule monitor ──────────────────────────────────────────────────
        if (!toEnqueue.isEmpty() && !Test.isRunningTest()) {
            Datetime fireAt   = Datetime.now().addMinutes(5);
            String   cronExpr = buildCronExpression(fireAt);
            String   jobName  = 'CRMAMonitor_' + Datetime.now().getTime();

            System.schedule(jobName, cronExpr, new CRMADataflowJobMonitorScheduler(toEnqueue));
        }
    }

    private static Map<String, CRMA_Dataflow_Config__c> loadExistingConfigs() {
        Map<String, CRMA_Dataflow_Config__c> configMap =
            new Map<String, CRMA_Dataflow_Config__c>();

        try {
            for (CRMA_Dataflow_Config__c record : [
                SELECT Id, Name, Dataflow_Id__c
                FROM CRMA_Dataflow_Config__c
            ]) {
                // Key = sourceAlias (stored in Name)
                configMap.put(record.Name, record);
            }
        } catch (Exception e) {
            System.debug('Error loading existing configs: ' + e.getMessage());
        }
        return configMap;
    }

    // ─── Update an existing dataflow definition (PATCH) ───────────────────────
    private static Boolean updateDataflow(String dataflowId, String sourceAlias,
                                          String targetAlias, String label) {
        try {
            String edgemartNode = 'Edgemart_' + sourceAlias;
            String registerNode = 'Register_' + targetAlias;

            Map<String, Object> definition = new Map<String, Object>{
                edgemartNode => new Map<String, Object>{
                    'action'     => 'edgemart',
                    'parameters' => new Map<String, Object>{
                        'alias' => sourceAlias
                    }
                },
                registerNode => new Map<String, Object>{
                    'action'     => 'sfdcRegister',
                    'parameters' => new Map<String, Object>{
                        'alias'         => targetAlias,
                        'name'          => label,
                        'source'        => edgemartNode,
                        'isSystemOwned' => true
                    }
                }
            };

            Map<String, Object> body = new Map<String, Object>{
                'definition' => definition
            };

            HttpRequest req = new HttpRequest();
            req.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/dataflows/' + dataflowId);
            req.setMethod('PATCH');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);
            req.setBody(JSON.serialize(body));

            HttpResponse res = new Http().send(req);
            System.debug('Update Dataflow Response (' + sourceAlias + '): ' + res.getBody());

            return res.getStatusCode() == 200;

        } catch (Exception e) {
            System.debug('Error updating dataflow: ' + e.getMessage());
            return false;
        }
    }

    // ── Cron helper ───────────────────────────────────────────────────────────
    private static String buildCronExpression(Datetime dt) {
        return String.format(
            '0 {0} {1} {2} {3} ? {4}',
            new List<Object>{
                dt.minute(),
                dt.hour(),
                dt.day(),
                dt.month(),
                dt.year()
            }
        );
    }

    // ─── Create a new dataflow (POST) ─────────────────────────────────────────
    private static String createDataflow(String sourceAlias, String targetAlias, String label) {

        String edgemartNode = 'Edgemart_' + sourceAlias;
        String registerNode = 'Register_' + targetAlias;

        Map<String, Object> definition = new Map<String, Object>{
            edgemartNode => new Map<String, Object>{
                'action'     => 'edgemart',
                'parameters' => new Map<String, Object>{
                    'alias' => sourceAlias
                }
            },
            registerNode => new Map<String, Object>{
                'action'     => 'sfdcRegister',
                'parameters' => new Map<String, Object>{
                    'alias'         => targetAlias,
                    'name'          => label,
                    'source'        => edgemartNode,
                    'isSystemOwned' => true
                }
            }
        };

        Map<String, Object> body = new Map<String, Object>{
            'name'       => 'Temp_Copy_' + sourceAlias,
            'label'      => 'Temp Copy ' + sourceAlias,
            'definition' => definition
        };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/dataflows');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(120000);
        req.setBody(JSON.serialize(body));

        HttpResponse res = new Http().send(req);
        System.debug('Create Dataflow Response (' + sourceAlias + '): ' + res.getBody());

        Object raw = JSON.deserializeUntyped(res.getBody());
        if (raw instanceof Map<String, Object>) {
            return (String)((Map<String, Object>) raw).get('id');
        }
        return null;
    }

    // ─── Run a dataflow job (POST) ────────────────────────────────────────────
    private static String runDataflow(String dataflowId) {

        Map<String, Object> body = new Map<String, Object>{
            'dataflowId' => dataflowId,
            'command'    => 'start'
        };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/dataflowjobs');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(120000);
        req.setBody(JSON.serialize(body));

        HttpResponse res = new Http().send(req);
        System.debug('Run Dataflow Response: ' + res.getBody());

        Map<String, Object> response =
            (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        return (String) response.get('id');
    }

    // ─── Reset dataflow definition (PATCH with empty definition) ─────────────
    public static void resetDataflow(String dataflowId) {

        HttpRequest patchReq = new HttpRequest();
        patchReq.setEndpoint(NC + '/services/data/' + API_VERSION + '/wave/dataflows/' + dataflowId);
        patchReq.setMethod('PATCH');
        patchReq.setHeader('Content-Type', 'application/json');
        patchReq.setTimeout(120000);

        Map<String, Object> patchBody = new Map<String, Object>{
            'definition' => new Map<String, Object>()
        };
        patchReq.setBody(JSON.serialize(patchBody));

        HttpResponse res = new Http().send(patchReq);
        if (res.getStatusCode() == 200) {
            System.debug('Dataflow reset successfully. All dependencies removed.');
        } else {
            System.debug('Error resetting dataflow: ' + res.getBody());
        }
    }

    // ─── Delete source dataset (DELETE) ──────────────────────────────────────
    global static void deleteDataset(String datasetAlias) {
        try {
            HttpRequest delReq = new HttpRequest();
            delReq.setEndpoint(
                NC + '/services/data/' + API_VERSION + '/wave/datasets/' + datasetAlias
            );
            delReq.setMethod('DELETE');
            delReq.setTimeout(120000);

            HttpResponse delRes = new Http().send(delReq);
            System.debug('Delete Dataset Response (' + datasetAlias + '): ' + delRes.getBody());

        } catch (Exception e) {
            System.debug('Error deleting dataset: ' + e.getMessage());
        }
    }
}