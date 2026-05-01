public class CRMAFieldAnalyzer implements Database.Batchable<String>, Database.AllowsCallouts, Database.Stateful, Schedulable {
    
    private static final String API_VERSION = 'v62.0';
    @TestVisible
    private static final Integer BATCH_SIZE = 1;
    @TestVisible
    private Map<String, List<String>> allDatasets;
    @TestVisible
    private Integer totalProcessed = 0;
    private Integer totalRecordsCreated = 0;
    @TestVisible
    private List<String> errors = new List<String>();
    
    public Iterable<String> start(Database.BatchableContext bc) {
        allDatasets = CRMAAssetService.getDatasetIds();
        if(allDatasets != null && !allDatasets.isEmpty()) {
            return allDatasets.keySet();
        } else {
            return new List<String>();
        }
    }
    
    public void execute(Database.BatchableContext bc, List<String> datasetIds) {
        for (String datasetId : datasetIds) {
            try {
                List<String> datasetDetails = allDatasets.get(datasetId);
                String currentVersionId = datasetDetails[0];
                String datasetName = datasetDetails[1];
                String datasetLabel = datasetDetails[2];
                
                System.enqueueJob(new CRMAFieldAnalyzerQueueable(datasetId, currentVersionId, datasetName, datasetLabel));
                // totalProcessed++;
                
            } catch (Exception e) {
                errors.add('Dataset ' + datasetId + ': ' + e.getMessage());
                System.debug('Error processing dataset ' + datasetId + ': ' + e.getMessage());
            }
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        // System.debug('Batch completed. Total datasets queued: ' + totalProcessed);
        try {
            // Abort all existing CRMAAssetServiceHelper scheduled jobs before scheduling new one
            abortExistingHelperJobs();

            Datetime runTime = Datetime.now().addMinutes(2);
            String cron = String.valueOf(runTime.second()) + ' ' +
                        String.valueOf(runTime.minute()) + ' ' +
                        String.valueOf(runTime.hour())   + ' ' +
                        String.valueOf(runTime.day())    + ' ' +
                        String.valueOf(runTime.month())  + ' ? ' +
                        String.valueOf(runTime.year());

            System.debug('Scheduling CRMAAssetServiceHelper to run at: ' + runTime + ' with CRON: ' + cron);

            if(!Test.isRunningTest()) {
                System.schedule(
                    'CRMAAssetServiceHelper - fieldAnalytics - ' + String.valueOf(runTime.getTime()),
                    cron,
                    new CRMAAssetServiceHelperScheduler('fieldAnalytics')
                );
            }
            
        } catch (Exception e) {
            System.debug('Error scheduling CRMAAssetServiceHelper: ' + e.getMessage() + ' at Line ' + e.getLineNumber());
        }

        if (!errors.isEmpty()) {
            System.debug('Errors encountered: ' + errors);
        }
    }

    // Aborts all existing AND completed CRMAAssetServiceHelper - fieldAnalytics jobs
    private void abortExistingHelperJobs() {
        try {
            List<CronTrigger> existingJobs = [
                SELECT Id 
                FROM CronTrigger 
                WHERE CronJobDetail.Name LIKE 'CRMAAssetServiceHelper - fieldAnalytics -%'
            ];
            
            for (CronTrigger job : existingJobs) {
                System.abortJob(job.Id);
            }
            
            if (!existingJobs.isEmpty()) {
                System.debug('Aborted ' + existingJobs.size() + ' existing CRMAAssetServiceHelper job(s)');
            }
        } catch (Exception e) {
            System.debug('Error aborting existing jobs: ' + e.getMessage());
        }
    }

    public static void deleteFieldAnalyzerRecords() {
        try {  
            List<CRMA_Field_Analyzer__c> allRecords = [Select Id from CRMA_Field_Analyzer__c where CreatedDate = Today];
            Database.Delete(allRecords, false);
            System.debug('in deleteFieldAnalyzerRecords');
        } catch(DmlException ex) {
            throw new DmlException('Error in CRMAFieldAnalyzer.deleteFieldAnalyzerRecords() method ' + ex.getMessage() + ' at Line ' + ex.getLineNumber());
        }
    }

    public void execute(SchedulableContext sc) {
        
        // Abort this scheduled job immediately after it fires
        if (sc != null) {
            try {
                System.abortJob(sc.getTriggerId());
                System.debug('Self-aborted scheduled job: ' + sc.getTriggerId());
            } catch (Exception e) {
                System.debug('Error self-aborting scheduled job: ' + e.getMessage());
            }
        }
        
        // Execute the batch job
        if(!Test.isRunningTest()) {
            Database.executeBatch(new CRMAFieldAnalyzer(), 1);
        }
    }
}