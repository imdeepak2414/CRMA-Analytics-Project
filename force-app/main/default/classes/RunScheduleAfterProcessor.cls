/**
* @File Name : RunScheduleAfterProcessor.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 13, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 13, 2025 |   | Initial Version
**/

public class RunScheduleAfterProcessor implements Queueable, Database.AllowsCallouts {

    private List<ProcessingState> processingStates;
    private Integer currentStateIndex;
    private static final Integer MAX_CALLOUTS = 90; // Safe buffer before 100 callout limit

    /**
     * Inner helper class to track per-record processing progress.
     */
    public class ProcessingState {
        public Id recordId;
        public List<String> allIds;
        public List<String> collectedNames;
        public Integer currentIdIndex;

        public ProcessingState(Id recId, String idsString) {
            this.recordId = recId;
            this.allIds = new List<String>();
            this.collectedNames = new List<String>();
            this.currentIdIndex = 0;

            if (String.isNotBlank(idsString)) {
                for (String id : idsString.split(';')) {
                    String trimmedId = id.trim();
                    if (String.isNotBlank(trimmedId)) {
                        allIds.add(trimmedId);
                    }
                }
            }
        }

        public Boolean isComplete() {
            return currentIdIndex >= allIds.size();
        }

        public String getNextId() {
            return isComplete() ? null : allIds[currentIdIndex];
        }

        public void addName(String name) {
            collectedNames.add(name);
            currentIdIndex++;
        }

        public String getNamesAsString() {
            return String.join(collectedNames, '; ');
        }
    }

    // Initial constructor
    public RunScheduleAfterProcessor(List<CRMA_Recipe__c> recipes) {
        this.processingStates = new List<ProcessingState>();
        this.currentStateIndex = 0;

        for (CRMA_Recipe__c rec : recipes) {
            processingStates.add(new ProcessingState(rec.Id, rec.Run_Schedule_After_ID__c));
        }
    }

    // Chaining constructor
    private RunScheduleAfterProcessor(List<ProcessingState> states, Integer stateIndex) {
        this.processingStates = states;
        this.currentStateIndex = stateIndex;
    }

    public void execute(QueueableContext context) {
        Integer calloutsInThisJob = 0;
        List<CRMA_Recipe__c> recordsToUpdate = new List<CRMA_Recipe__c>();

        while (currentStateIndex < processingStates.size() && calloutsInThisJob < MAX_CALLOUTS) {
            ProcessingState state = processingStates[currentStateIndex];

            if (!state.isComplete()) {
                String assetId = state.getNextId();
                try {
                    String assetName = CRMARecipeSyncBatch.getRunScheduleAfterName(assetId);
                    state.addName(String.isNotBlank(assetName) ? assetName : assetId);
                    calloutsInThisJob++;
                } catch (Exception e) {
                    System.debug('Error fetching name for asset ID ' + assetId + ': ' + e.getMessage());
                    state.addName(assetId + ' (Error)');
                    state.currentIdIndex++;
                }
            }

            // If the current record’s all IDs processed — prepare for DML
            if (state.isComplete()) {
                recordsToUpdate.add(new CRMA_Recipe__c(
                    Id = state.recordId,
                    Run_Schedule_After_Name__c = state.getNamesAsString(),
					Run_Schedule_After_Name_MV__c = state.getNamesAsString()
                ));
                currentStateIndex++;
            }
        }

        // Update the processed records
        if (!recordsToUpdate.isEmpty()) {
            try {
                update recordsToUpdate;
                System.debug('Updated ' + recordsToUpdate.size() + ' records in this job.');
            } catch (Exception e) {
                System.debug('Error during update: ' + e.getMessage());
            }
        }

        // Continue processing remaining records
        if (currentStateIndex < processingStates.size()) {
            System.debug('Chaining next job: ' + currentStateIndex + '/' + processingStates.size());
            System.enqueueJob(new RunScheduleAfterProcessor(processingStates, currentStateIndex));
        } else {
            System.debug('RunScheduleAfterProcessor completed. Total records: ' + processingStates.size());
        }
    }
}