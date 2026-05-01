/**
* @File Name : CRMARecipeJobService.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 6, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 6, 2025 |   | Initial Version
**/

public class CRMARecipeJobService {

    private static final String NC = 'callout:CRMA_SF_API';

    // Sync Recipe
    public static void syncRecipe() {
        List<CRMA_Recipe__c> allRecipe = fetchAllRecipes();
        List<CRMA_Recipe__c> allConnectors = fetchConnectors();
        List<CRMA_Recipe__c> allDataFlows = fetchAllDataFlows();
        
        
        List<CRMA_Recipe__c> allEle = new List<CRMA_Recipe__c>();
        if(allRecipe != null && !allRecipe.isEmpty()) {
            allEle.addall(allRecipe);
        }
        if(allConnectors != null && !allConnectors.isEmpty()) {
            allEle.addall(allConnectors);
        }
        if(allDataFlows != null  && !allDataFlows.isEmpty()) {
            allEle.addall(allDataFlows);
        }
        
        if(allEle != null) {
            if (Test.isRunningTest()) {
                System.debug('Size of Allelle : ' + allEle.size());
                for(CRMA_Recipe__c rec : allEle) {
                    //Database.executeBatch(new CRMARecipeSyncBatch(new List<CRMA_Recipe__c>{rec}), 1);
                }
            } else {
                Database.executeBatch(new CRMARecipeSyncBatch(allEle), 1);
            }
        }
    }
    
    // Get all Recipes and store in custom object
    public static List<CRMA_Recipe__c> fetchAllRecipes() {
        List<Map<String, Object>> allRecipe = CRMAAssetService.fetchAllPages('recipes');
        List<CRMA_Recipe__c> records = new List<CRMA_Recipe__c>();
        
        for (Map<String, Object> asset : allRecipe) {
            if (asset == null) continue;
            
            String eleType = '';
            if((String) asset.get('type') == 'recipe') {
                eleType = 'Recipe';
            }
            String scheduleMode   = (String) asset.get('scheduleType');
            Map<String, Object> scheduleAttributes = 
                asset.containsKey('scheduleAttributes') ? (Map<String, Object>)asset.get('scheduleAttributes') : null;
            
            // --- Extract Time ---
            String finalTime = '';
            String timeZoneName = '';
            if (scheduleAttributes != null && scheduleAttributes.containsKey('time')) {
                Map<String, Object> timeF = (Map<String, Object>) scheduleAttributes.get('time');
                if (timeF != null) {
                    Integer hr = timeF.containsKey('hour') ? (Integer)timeF.get('hour') : null;
                    Integer min = timeF.containsKey('minute') ? (Integer)timeF.get('minute') : null;
                    
                    if (timeF.containsKey('timeZone')) {
                        Map<String, Object> timeZone = (Map<String, Object>) timeF.get('timeZone');
                        timeZoneName = timeZone != null && timeZone.containsKey('name') ? (String)timeZone.get('name') : '';
                    }
                    
                    if (hr != null && min != null) {
                        finalTime = getTime(hr, min);
                        // finalTime = String.valueOf(hr) + ':' + String.valueOf(min);
                    }
                }
            }
            
            // --- Stop Schedule ---
            Integer lastHour = (scheduleAttributes != null && scheduleAttributes.containsKey('lastHour')) 
                ? (Integer) scheduleAttributes.get('lastHour') : null;
            String stopAtTime = (lastHour != null) ? getTime(lastHour, 0) : '';
            // String stopAtTime = (lastHour != null) ? String.valueOf(lastHour) + ':' + String.valueOf(00) : '';
            
            // --- Run Every ---
            String minutelyInterval = (scheduleAttributes != null && scheduleAttributes.containsKey('minutelyInterval')) 
                ? String.valueOf(scheduleAttributes.get('minutelyInterval')) : null;
            String hourlyInterval   = (scheduleAttributes != null && scheduleAttributes.containsKey('hourlyInterval')) 
                ? String.valueOf(scheduleAttributes.get('hourlyInterval')) : null;
            String frequency        = (scheduleAttributes != null && scheduleAttributes.containsKey('frequency')) 
                ? (String) scheduleAttributes.get('frequency') : '';
            
            String runEvery = '';
            String runEveryText = '';
            String onTheText = '';
            if (frequency == 'minutely') {
                runEvery = minutelyInterval;
                runEveryText = 'Minute(s)';
            } else if (frequency == 'hourly') {
                runEvery = hourlyInterval;
                runEveryText = 'Hour(s)';
            } else if (frequency == 'monthlyrelative') {
                // onTheText = 'of every month';
                onTheText = 'of ' + capitalizeWord('every') + ' ' + capitalizeWord('month');
            }
            
            // --- Days Run On ---
            List<Object> runOnList = (scheduleAttributes != null && scheduleAttributes.containsKey('daysOfWeek')) 
                ? (List<Object>)scheduleAttributes.get('daysOfWeek') : null;
            String runOn = getCommaSeperatedVal(runOnList, true);
            
            // --- On Dates ---
            List<Object> onDatesList = (scheduleAttributes != null && scheduleAttributes.containsKey('daysOfMonth')) 
                ? (List<Object>)scheduleAttributes.get('daysOfMonth') : null;
            String onDates = getCommaSeperatedVal(onDatesList, false);
            
            // --- On The ---
            String weekInMonth = (scheduleAttributes.containsKey('weekInMonth') && scheduleAttributes.get('weekInMonth') != null)
                ? (String)scheduleAttributes.get('weekInMonth')
                : '';
            
            String dayInWeek = (scheduleAttributes.containsKey('dayInWeek') && scheduleAttributes.get('dayInWeek') != null)
                ? (String)scheduleAttributes.get('dayInWeek')
                : '';
            
            String onThe = capitalizeWord(weekInMonth) + ' ' + capitalizeWord(dayInWeek) + ' ' + onTheText;
            
            
            // --- Last Scheduled On ---
            Map<String, Object> eventsLevel1 = (scheduleAttributes != null && scheduleAttributes.containsKey('events'))
                ? (Map<String, Object>)scheduleAttributes.get('events')
                : null;
            
            List<Object> eventsLevel2 = (eventsLevel1 != null && eventsLevel1.containsKey('events'))
                ? (List<Object>)eventsLevel1.get('events')
                : null;
            
            Map<String, Object> item1Folder;
            if (eventsLevel2 != null && !eventsLevel2.isEmpty()) {
                // Assuming first element is [Item 1]
                item1Folder = (Map<String, Object>)eventsLevel2[0];
            } else {
                item1Folder = null;
            }
            
            // Get createdDate
            Datetime lastScheduleOn;
            String eventType;
            String lastScheduleCreatedById;
            String lastUpdatedType;
            if (item1Folder != null && item1Folder.containsKey('createdDate')) {
                String createdDateStr = (String)item1Folder.get('createdDate'); // e.g. "2025-09-03T11:28:06.000Z"
                
                if (!String.isBlank(createdDateStr)) {
                    // Clean up the string
                    createdDateStr = createdDateStr.replace('T', ' '); // replace T with space
                    createdDateStr = createdDateStr.replace('Z', '');  // remove Z
                    if (createdDateStr.contains('.')) {
                        createdDateStr = createdDateStr.substring(0, createdDateStr.indexOf('.')); // strip milliseconds
                    }
                    
                    // Now parse safely
                    lastScheduleOn = Datetime.valueOfGmt(createdDateStr);
                }
                
                // Get Last Update Type and Last Update By Id
                eventType = (String)item1Folder.get('eventType');
                Map<String, Object> lastSchdeuleCreatedBy = (Map<String, Object>)item1Folder.get('createdBy');
                lastScheduleCreatedById = (String)lastSchdeuleCreatedBy.get('id');
                
                Map<String, String> eventTypeMap = new Map<String, String>{
                    'JobScheduleModified' => 'Modified',
                        'JobUnscheduled'      => 'Unscheduled',
                        'JobScheduled'        => 'Scheduled'
                        };
                            
                            lastUpdatedType = eventTypeMap.containsKey(eventType) 
                            ? eventTypeMap.get(eventType) 
                            : '';
            }
            
            
            
            
            
            
            
            // --- Create Custom Object Record ---
            CRMA_Recipe__c newRec = new CRMA_Recipe__c();
            newRec.Recipe_Id__c  = asset.containsKey('id') ? (String) asset.get('id') : null;
            newRec.Recipe_Name__c = asset.containsKey('label') ? (String) asset.get('label') : null;
            newRec.Last_Updated__c = lastScheduleOn;
            newRec.Type__c = eleType;
            newRec.Last_Updated_By_Id__c = lastScheduleCreatedById;
            newRec.Last_Update_Type__c = lastUpdatedType;
            
            if (scheduleMode == 'timedriven') {
                newRec.Schedule_Mode__c = 'Time-Based';
                newRec.Schedule_By__c   = frequency != null ? frequency : '';
                newRec.Start_At_Time__c      = (String.isNotBlank(finalTime) ? finalTime : '') + 
                    (String.isNotBlank(timeZoneName) ? ' ' + timeZoneName : '');
                newRec.Stop_Schedule_At_Specific_Time__c = (lastHour != null);
                newRec.Stop_At_Time__c  = (String.isNotBlank(stopAtTime) ? stopAtTime + ((String.isNotBlank(timeZoneName) ? ' ' + timeZoneName : '')) : '');
                newRec.Run_Every__c     = (String.isNotBlank(runEvery) ? runEvery : '') + ' ' + runEveryText;
                // newRec.Run_Every_Hours__c     = (String.isNotBlank(runEvery) ? runEvery : '');
                newRec.Days_Run_On__c   = runOn != null ? runOn : '';
                newRec.Days_Run_On_MV__c   = runOn != null ? runOn : '';
                newRec.Specific_Dates__c      = onDates != null ? onDates : '';
                newRec.Specific_Dates_MV__c      = onDates != null ? onDates : '';
                newRec.Relative_Date__c        = onThe;
            } else if(scheduleMode == 'eventdriven'){
                List<String> runScheduleAfter = getRunScheduleAfter(scheduleAttributes);
                newRec.Schedule_Mode__c = 'Event-Based';
                System.debug('runScheduleAfter[0] ' + runScheduleAfter[0]);
                if (runScheduleAfter[0].contains('The Salesforce local connection syncs.')) {
                    newRec.Local_Connection_Syncs__c = true;
                }
                if (runScheduleAfter[0].contains('The Salesforce external connection syncs.')) {
                    newRec.External_Connection_Syncs__c = true;
                }
                
                // newRec.Run_Schedule_After_Id__c = runScheduleAfter[0];
                newRec.Run_Schedule_After_ID__c = runScheduleAfter[1];
                newRec.Run_Schedule_After_ID_MV__c = runScheduleAfter[1];
                // newRec.List_of_CSVs_dataflows_recipes_run__c = runScheduleAfter[1];
                newRec.Schedule_By__c = 'event';
            } else {
                newRec.Schedule_Mode__c = 'Not Scheduled';
            }
            
            records.add(newRec);
        }
        
        if (!records.isEmpty()) {
            return records;
        }
        return null;
    }
    
    // Convert hour & minute to 12hr format
    public static String getTime(Integer hr, Integer min) {
        if (hr == null || min == null) return '';
        // reject obviously invalid minutes (optional — change to mod behavior if you prefer)
        if (min < 0 || min > 59) return '';
        
        // normalize hour into 0..23
        Integer displayHour = Math.mod(hr, 24);
        if (displayHour < 0) displayHour += 24;
        
        String displayHr = (displayHour < 10) ? '0' + String.valueOf(displayHour) : String.valueOf(displayHour);
        String displayMin = (min < 10) ? '0' + String.valueOf(min) : String.valueOf(min);
        
        return displayHr + ':' + displayMin;
    }
    
    // build comma-separated string
    public static String getCommaSeperatedVal(List<Object> listdata, Boolean capitalizeFirstLetter) {
        if (listdata == null || listdata.isEmpty()) return null;
        
        List<String> out = new List<String>();
        for (Object o : listdata) {
            if (o == null) continue;
            String s = String.valueOf(o).trim();
            if (s.length() == 0) continue;
            
            if (capitalizeFirstLetter) {
                s = capitalizeFirstChar(s);
            }
            out.add(s);
        }
        return out.isEmpty() ? null : String.join(out, '; ');
    }
    
    private static String capitalizeFirstChar(String s) {
        s = s.trim().toLowerCase();
        if (s.length() == 0) return s;
        if (s.length() == 1) return s.toUpperCase();
        return s.substring(0,1).toUpperCase() + s.substring(1);
    }
    
    public static String capitalizeWord(String word) {
        if (String.isBlank(word)) {
            return word;
        }
        word = word.trim();
        return word.substring(0, 1).toUpperCase() + 
            (word.length() > 1 ? word.substring(1).toLowerCase() : '');
    }
    
    public static List<String> getRunScheduleAfter(Map<String, Object> scheduleAttributes) {
        String triggerRule = (String)scheduleAttributes.get('triggerRule');
        
        // Initialize variables
        String salesforceLocal = '';
        String salesforceExternal = '';
        String elements = '';
        String ListofElements = '';
        
        // Check for Salesforce local
        if (triggerRule != null && triggerRule.contains('$ALL_SALESFORCE_OBJECTS')) {
            salesforceLocal = 'The Salesforce local connection syncs.';
        }
        
        // Check for Salesforce external
        if (triggerRule != null && triggerRule.contains('$ALL_EXTERNAL_OBJECTS')) {
            salesforceExternal = 'The Salesforce external connection syncs.';
        }
        
        // Check for other elements
        if (triggerRule != null && (triggerRule.contains('edgemart') || triggerRule.contains('recipe') || triggerRule.contains('dataflow'))) {
            elements = 'The selected CSVs are updated or dataflows/recipes run.';
            
            // Split triggerRule by ' AND ' to get all individual elements
            // List<String> parts = triggerRule.split(' AND ');
            // for (String part : parts) {
            //     // Include only edgemart, dataflow, or recipe items
            //     if (part.startsWith('edgemart:') || part.startsWith('recipe:') || part.startsWith('dataflow:')) {
            //         if (String.isNotBlank(ListofElements)) {
            //             ListofElements += ' AND ';
            //         }
            //         ListofElements += part;
            //     }
            // }
            
            // Split triggerRule by ' AND ' to get all individual elements
            List<String> parts = triggerRule.split(' AND ');
            List<String> idList = new List<String>();
            
            for (String part : parts) {
                if (part.startsWith('edgemart:') || part.startsWith('recipe:') || part.startsWith('dataflow:')) {
                    // extract only the id after ":"
                    List<String> subParts = part.split(':');
                    if (subParts.size() > 1) {
                        idList.add(subParts[1]);
                    }
                }
            }
            
            // join IDs into a single string
            ListofElements = String.join(idList, '; ');
        }
        
        // Build final string dynamically without extra commas
        List<String> partsToJoin = new List<String>();
        if (String.isNotBlank(salesforceLocal)) partsToJoin.add(salesforceLocal);
        if (String.isNotBlank(salesforceExternal)) partsToJoin.add(salesforceExternal);
        if (String.isNotBlank(elements)) partsToJoin.add(elements);
        
        String finalString = String.join(partsToJoin, ', ');
        
        return new List<String>{finalString, ListofElements};
            }
    
    
    // Fetch Connectors
    public static List<CRMA_Recipe__c> fetchConnectors() {
        List<Map<String, Object>> allRecipe = CRMAAssetService.fetchAllPages('dataConnectors');
        List<CRMA_Recipe__c> records = new List<CRMA_Recipe__c>();
        
        for (Map<String, Object> asset : allRecipe) {
            if (asset == null) continue;
            
            String eleType = '';
            if((String) asset.get('type') == 'dataconnector') {
                eleType = 'Connector';
            }
            Map<String, Object> ingestionSchedule = 
                asset.containsKey('ingestionSchedule') ? (Map<String, Object>)asset.get('ingestionSchedule') : null;
            
            // --- Extract Time ---
            String finalTime = '';
            String timeZoneName = '';
            String scheduleMode = '';
            if (ingestionSchedule != null && ingestionSchedule.containsKey('time')) {
                scheduleMode = 'Time-Based';
                Map<String, Object> timeF = (Map<String, Object>) ingestionSchedule.get('time');
                if (timeF != null) {
                    Integer hr = timeF.containsKey('hour') ? (Integer)timeF.get('hour') : null;
                    Integer min = timeF.containsKey('minute') ? (Integer)timeF.get('minute') : null;
                    
                    if (timeF.containsKey('timeZone')) {
                        Map<String, Object> timeZone = (Map<String, Object>) timeF.get('timeZone');
                        timeZoneName = timeZone != null && timeZone.containsKey('name') ? (String)timeZone.get('name') : '';
                    }
                    
                    if (hr != null && min != null) {
                        finalTime = getTime(hr, min);
                        // finalTime = String.valueOf(hr) + ':' + String.valueOf(min);
                    }
                }
            }else {
                scheduleMode = 'Not Scheduled';
            }
            
            // --- Stop Schedule ---
            Integer lastHour = (ingestionSchedule != null && ingestionSchedule.containsKey('lastHour')) 
                ? (Integer) ingestionSchedule.get('lastHour') : null;
            String stopAtTime = (lastHour != null) ? getTime(lastHour, 0) : '';
            // String stopAtTime = (lastHour != null) ? String.valueOf(lastHour) + ':' + String.valueOf(0) : '';
            
            // --- Run Every ---
            String minutelyInterval = (ingestionSchedule != null && ingestionSchedule.containsKey('minutelyInterval')) 
                ? String.valueOf(ingestionSchedule.get('minutelyInterval')) : null;
            String hourlyInterval   = (ingestionSchedule != null && ingestionSchedule.containsKey('hourlyInterval')) 
                ? String.valueOf(ingestionSchedule.get('hourlyInterval')) : null;
            String frequency        = (ingestionSchedule != null && ingestionSchedule.containsKey('frequency')) 
                ? (String) ingestionSchedule.get('frequency') : '';
            
            String runEvery = '';
            String runEveryText = '';
            String onTheText = '';
            if (frequency == 'minutely') {
                runEvery = minutelyInterval;
                runEveryText = 'Minute(s)';
            } else if (frequency == 'hourly') {
                runEvery = hourlyInterval;
                runEveryText = 'Hour(s)';
            } else if (frequency == 'monthlyrelative') {
                // onTheText = 'of every month';
                onTheText = 'of ' + capitalizeWord('every') + ' ' + capitalizeWord('month');
            }
            
            // --- Days Run On ---
            List<Object> runOnList = (ingestionSchedule != null && ingestionSchedule.containsKey('daysOfWeek')) 
                ? (List<Object>)ingestionSchedule.get('daysOfWeek') : null;
            String runOn = getCommaSeperatedVal(runOnList, true);
            
            // --- On Dates ---
            List<Object> onDatesList = (ingestionSchedule != null && ingestionSchedule.containsKey('daysOfMonth')) 
                ? (List<Object>)ingestionSchedule.get('daysOfMonth') : null;
            String onDates = getCommaSeperatedVal(onDatesList, false);
            
            // --- On The ---
            String weekInMonth = (ingestionSchedule.containsKey('weekInMonth') && ingestionSchedule.get('weekInMonth') != null)
                ? (String)ingestionSchedule.get('weekInMonth')
                : '';
            
            String dayInWeek = (ingestionSchedule.containsKey('dayInWeek') && ingestionSchedule.get('dayInWeek') != null)
                ? (String)ingestionSchedule.get('dayInWeek')
                : '';
            
            String onThe = capitalizeWord(weekInMonth) + ' ' + capitalizeWord(dayInWeek) + ' ' + onTheText;
            
            
            // --- Last Scheduled On ---
            Map<String, Object> eventsLevel1 = (ingestionSchedule != null && ingestionSchedule.containsKey('events'))
                ? (Map<String, Object>)ingestionSchedule.get('events')
                : null;
            
            List<Object> eventsLevel2 = (eventsLevel1 != null && eventsLevel1.containsKey('events'))
                ? (List<Object>)eventsLevel1.get('events')
                : null;
            
            Map<String, Object> item1Folder;
            if (eventsLevel2 != null && !eventsLevel2.isEmpty()) {
                // Assuming first element is [Item 1]
                item1Folder = (Map<String, Object>)eventsLevel2[0];
            } else {
                item1Folder = null;
            }
            
            // Get createdDate
            Datetime lastScheduleOn;
            String eventType;
            String lastScheduleCreatedById;
            String lastUpdatedType;
            if (item1Folder != null && item1Folder.containsKey('createdDate')) {
                String createdDateStr = (String)item1Folder.get('createdDate'); // e.g. "2025-09-03T11:28:06.000Z"
                
                if (!String.isBlank(createdDateStr)) {
                    // Clean up the string
                    createdDateStr = createdDateStr.replace('T', ' '); // replace T with space
                    createdDateStr = createdDateStr.replace('Z', '');  // remove Z
                    if (createdDateStr.contains('.')) {
                        createdDateStr = createdDateStr.substring(0, createdDateStr.indexOf('.')); // strip milliseconds
                    }
                    
                    // Now parse safely
                    lastScheduleOn = Datetime.valueOfGmt(createdDateStr);
                }
                
                // Get Last Update Type and Last Update By Id
                eventType = (String)item1Folder.get('eventType');
                Map<String, Object> lastSchdeuleCreatedBy = (Map<String, Object>)item1Folder.get('createdBy');
                lastScheduleCreatedById = (String)lastSchdeuleCreatedBy.get('id');
                
                Map<String, String> eventTypeMap = new Map<String, String>{
                    'JobScheduleModified' => 'Modified',
                        'JobUnscheduled'      => 'Unscheduled',
                        'JobScheduled'        => 'Scheduled'
                        };
                            
                            lastUpdatedType = eventTypeMap.containsKey(eventType) 
                            ? eventTypeMap.get(eventType) 
                            : '';
            }
            
            
            // --- Create Custom Object Record ---
            CRMA_Recipe__c newRec = new CRMA_Recipe__c();
            newRec.Recipe_Id__c  = asset.containsKey('id') ? (String) asset.get('id') : null;
            newRec.Recipe_Name__c = asset.containsKey('label') ? (String) asset.get('label') : null;
            newRec.Last_Updated__c = lastScheduleOn;
            newRec.Type__c = eleType;
            
            newRec.Schedule_Mode__c = scheduleMode;
            newRec.Schedule_By__c   = frequency != null ? frequency : '';
            newRec.Start_At_Time__c      = (String.isNotBlank(finalTime) ? finalTime : '') + 
                (String.isNotBlank(timeZoneName) ? ' ' + timeZoneName : '');
            newRec.Stop_Schedule_At_Specific_Time__c = (lastHour != null);
            newRec.Stop_At_Time__c  = (String.isNotBlank(stopAtTime) ? stopAtTime + ((String.isNotBlank(timeZoneName) ? ' ' + timeZoneName : '')) : '');
            newRec.Run_Every__c     = (String.isNotBlank(runEvery) ? runEvery : '') + ' ' + runEveryText;
            // newRec.Run_Every_Hours__c     = (String.isNotBlank(runEvery) ? runEvery : '');
            newRec.Days_Run_On__c   = runOn != null ? runOn : '';
            newRec.Days_Run_On_MV__c   = runOn != null ? runOn : '';
            newRec.Specific_Dates__c      = onDates != null ? onDates : '';
            newRec.Specific_Dates_MV__c      = onDates != null ? onDates : ''; // On_Dates
            newRec.Relative_Date__c        = onThe; // On_The
            List<String> runScheduleAfter = getRunScheduleAfter(ingestionSchedule);
            // newRec.Run_Schedule_After_Id__c = runScheduleAfter[0];
            newRec.Run_Schedule_After_ID__c = runScheduleAfter[1];
            newRec.Run_Schedule_After_ID_MV__c = runScheduleAfter[1];
            // newRec.List_of_CSVs_dataflows_recipes_run__c = runScheduleAfter[1];
            newRec.Last_Updated_By_Id__c = lastScheduleCreatedById;
            newRec.Last_Update_Type__c = lastUpdatedType;
            records.add(newRec);
        }
        
        if (!records.isEmpty()) {
            return records;
        }
        return null;
    }
    
    // Sync Jobs
    public static void syncJobs() {
        List<CRMA_Job__c> allJob = fetchAllJobs();
        if(allJob != null) {
            Database.executeBatch(new CRMAJobSyncBatch(allJob), 100);
        }
    }
    
    // To Fetch Jobs
    public static List<CRMA_Job__c> fetchAllJobs() {
        try {
            List<Map<String, Object>> allJob = CRMAAssetService.fetchAllPages('dataflowJobs?pageSize=200');
            // Map<String, String> recipeMap = getCRMARecipes();
            List<CRMA_Job__c> records = new List<CRMA_Job__c>();
            System.debug('allJob in fetchAllJobs' + allJob);
            for (Map<String, Object> asset : allJob) {
                if (asset == null) continue;
                String jobType =  asset.containsKey('jobType') ? (String) asset.get('jobType') : null;
                String status = asset.containsKey('status') ? (String) asset.get('status') : '';
                
                // if(jobType.contains('recipe') && (status != 'Running' && status != 'Queued')) {
                if((status != 'Running' && status != 'Queued')) {
                    String label = asset.containsKey('label') ? (String) asset.get('label') : null;
                    Integer durationSecs = asset.containsKey('duration') ? (Integer) asset.get('duration') : null;
                    Decimal duration = formatSeconds(durationSecs);
                    String url = asset.containsKey('url') ? (String) asset.get('url') : null;
                    Integer waitTimeSec = asset.containsKey('waitTime') ? (Integer) asset.get('waitTime') : null;
                    Decimal waitTime = formatSeconds(waitTimeSec);
                    DateTime startedDate = asset.containsKey('startDate') ? 
                        DateTime.valueOfGmt(((String)asset.get('startDate'))
                                            .replace('T', ' ')
                                            .replace('Z','')) 
                        : null;
                    // --- Create Custom Object Record ---
                    CRMA_Job__c newJob = new CRMA_Job__c();
                    newJob.Recipe_Url__c = url;
                    newJob.Job_Id__c = asset.containsKey('id') ? (String) asset.get('id') : '';
                    newJob.Status__c = status;
                    newJob.Started__c = startedDate;
                    newJob.Duration_In_Minutes__c = duration;
                    newJob.Wait_Time_In_Minutes__c = waitTime;
                    newJob.Origin__c = label;
                    newJob.Job_Type__c = jobType;
                    records.add(newJob);
                }
            }
            
            if (!records.isEmpty()) {
                return records;
            }
        }catch(Exception ex) {
            System.debug('Error in fetchAllJobs in job '+ ex.getMessage() + '  ' +ex.getLineNumber());
            return null;
        }
        return null;
    }
    
    public static Decimal formatSeconds(Integer totalSecs) {
        if (totalSecs == null) return 0.00;
        Decimal totalMinutesRounded = (Decimal.valueOf(totalSecs) / 60).setScale(2);
        // String formattedTime = DateTime.valueOf(totalSecs * 1000).formatGMT('HH:mm:ss');
        return totalMinutesRounded;
    }
    
    // Get CRMA Recipes from org
    public static Map<String, String>  getCRMARecipes(String endpoint) {
        Map<String, String> recipeDetail = new Map<String, String>();
        try { 
            System.debug('in getCRMARecipes');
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
                    Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    Map<String, Object> source = result.containsKey('source') ? (Map<String, Object>) result.get('source') : null;
                    if(source != null) {
                        String id = source.containsKey('id') ? (String) source.get('id') : null;
                        String name = source.containsKey('name') ? (String) source.get('name') : null;
                        String url = source.containsKey('url') ? (String) source.get('url') : null;
                        System.debug('id ' + id);
                        recipeDetail.put('recipeId', id);
                        recipeDetail.put('recipeName', name);
                        recipeDetail.put('recipeUrl', url);
                    }else {
                        recipeDetail.put('recipeId', '');
                        recipeDetail.put('recipeName', '');
                        recipeDetail.put('recipeUrl', '');
                    }
                } else {
                    // System.debug('Error fetching ' + endpoint + ': ' + res.getBody());
                    throw new CalloutException('Error fetching' + endpoint + ': ' + res.getBody());
                }
            }
        }catch(CalloutException ex) {
            throw new CalloutException('Error in CRMARecipeJobService.getCRMARecipes() method ' + ex.getMessage() + ' at Line ' +  ex.getLineNumber());
        }
        return recipeDetail;
    }
    
    public static List<CRMA_Recipe__c> fetchAllDataFlows() {
        List<Map<String, Object>> allDataFlows = CRMAAssetService.fetchAllPages('dataflows');
        List<CRMA_Recipe__c> records = new List<CRMA_Recipe__c>();
        
        for (Map<String, Object> asset : allDataFlows){
            
            Map<String, object> lastModifiedBy = asset.containsKey('lastModifiedBy') ? (Map<String, object>) asset.get('lastModifiedBy') : null;
            String scheduleAttributes = asset.containsKey('scheduleAttributes') ? (String) asset.get('scheduleAttributes') : null;
            // --- Create Custom Object Record ---
            CRMA_Recipe__c newRec = new CRMA_Recipe__c();
            newRec.Recipe_Id__c  = asset.containsKey('id') ? (String) asset.get('id') : null;
            newRec.Recipe_Name__c = asset.containsKey('label') ? (String) asset.get('label') : null;
            String lastModifiedDate = (String)asset.get('lastModifiedDate');
            Datetime lastScheduleOn;
            if (!String.isBlank(lastModifiedDate)) {
                // Clean up the string
                lastModifiedDate = lastModifiedDate.replace('T', ' '); // replace T with space
                lastModifiedDate = lastModifiedDate.replace('Z', '');  // remove Z
                if (lastModifiedDate.contains('.')) {
                    lastModifiedDate = lastModifiedDate.substring(0, lastModifiedDate.indexOf('.')); // strip milliseconds
                }
                
                // Now parse safely
                lastScheduleOn = Datetime.valueOfGmt(lastModifiedDate);
            }
            newRec.Last_Updated__c = lastScheduleOn;
            newRec.Type__c = 'Dataflow';
            newRec.Last_Updated_By_Id__c = lastModifiedBy.containsKey('id') ? (String) asset.get('id') : null;
            newRec.Last_Update_Type__c = scheduleAttributes != null ? 'Scheduled' : 'Unscheduled';
            
            // ScheduleConfig config;
            if(scheduleAttributes != null) {
                CRMARecipeJobService.ScheduleConfig config = CRMARecipeJobService.fromEncodedJson(scheduleAttributes);
                String scheduleType = config.scheduleType;
                System.debug('scheduleType ' + config.scheduleType);
                System.debug('triggerRule ' + config.triggerRule);
                if (scheduleType == 'minutely' || scheduleType == 'hourly' || scheduleType == 'weekly' || scheduleType == 'monthly' || scheduleType == 'monthlyrelative') {
                    newRec.Schedule_Mode__c = 'Time-Based';
                    newRec.Schedule_By__c   = scheduleType != null ? scheduleType : '';
                    String finalTime = '';
                    if(config.startTime.hour != null && config.startTime.minute != null) {
                        finalTime = getTime(config.startTime.hour, config.startTime.minute);
                    }
                    newRec.Start_At_Time__c      = (String.isNotBlank(finalTime) ? finalTime : '') + 
                        (String.isNotBlank(config.timeZone) ? ' ' + config.timeZone : '');
                    newRec.Stop_Schedule_At_Specific_Time__c = (config.lastHour != null);
                    
                    String stopTime = getTime(config.lastHour, 0);
                    if(config.lastHour != null) {
                        newRec.Stop_At_Time__c  = (stopTime != null ? stopTime + ((String.isNotBlank(config.timeZone) ? ' ' + config.timeZone : '')) : '');
                    }
                    String runEvery;
                    String runEveryText = '';
                    if(config.minutelyInterval != null) {
                        runEvery = config.minutelyInterval;
                        runEveryText = 'Minute(s)';
                    }else if(config.hourlyInterval != null) {
                        runEvery = config.hourlyInterval;
                        runEveryText = 'Hour(s)';
                    }
                    
                    
                    
                    // newRec.Run_Every_Hours__c     = (runEvery != null ? runEvery : '');
                    newRec.Run_Every__c     = (String.isNotBlank(runEvery) ? runEvery : '') + ' ' + runEveryText;
                    String runOn = getCommaSeperatedVal(config.daysOfWeek, true);
                    newRec.Days_Run_On__c   = runOn != null ? runOn : '';
                    newRec.Days_Run_On_MV__c   = runOn != null ? runOn : '';
                    String onDates = getCommaSeperatedVal(config.daysOfMonth, false);
                    newRec.Specific_Dates__c      = onDates != null ? onDates : '';
                    newRec.Specific_Dates_MV__c      = onDates != null ? onDates : '';
                    if(config.weekInMonth != null && config.dayInWeek != null) {
                        String onTheText = 'of ' + capitalizeWord('every') + ' ' + capitalizeWord('month');
                        String onThe = capitalizeWord(config.weekInMonth) + ' ' + capitalizeWord(config.dayInWeek) + ' ' + onTheText;
                        newRec.Relative_Date__c        = onThe;
                    }
                } else if(scheduleType == 'eventdriven'){
                    List<String> runScheduleAfter = getTriggerRuleForDataFlow(config.triggerRule);
                    newRec.Schedule_Mode__c = 'Event-Based';
                    newRec.Run_Schedule_After_ID__c = runScheduleAfter[1];
                    newRec.Run_Schedule_After_ID_MV__c = runScheduleAfter[1];
                    newRec.Schedule_By__c = 'event';
                } 
            }else {
                newRec.Schedule_Mode__c = 'Not Scheduled';
            }
            
            
            records.add(newRec);
        }
        
        if (!records.isEmpty()) {
            return records;
        }
        return null;
        
        
        
    }
    
    public class ScheduleConfig {
        public String scheduleType;
        public String timeZone;
        public StartTime startTime;   // Reference outer class inner type
        
        public String minutelyInterval;
        public String hourlyInterval;
        public Integer lastHour;
        public List<String> daysOfWeek;
        public List<String> daysOfMonth;
        public String weekInMonth;
        public String dayInWeek;
        public String triggerRule;
    }
    
    public class StartTime {
        public Integer hour;
        public Integer minute;
    }
    
    public static ScheduleConfig fromEncodedJson(String encodedJson) {
        String decoded = encodedJson.replace('&quot;', '"');
        
        return (ScheduleConfig) JSON.deserialize(decoded, ScheduleConfig.class);
    }
    
    public static List<String> getTriggerRuleForDataFlow(String triggerRule) {
        
        String ListofElements = '';
        String runafter = '';
        
        // Boolean flags
        Boolean hasSalesforceObjects = triggerRule.contains('$ALL_SALESFORCE_OBJECTS');
        Boolean hasDataflowOrRecipeOrEdgemart = 
            triggerRule.contains('dataflow:') || 
            triggerRule.contains('recipe:') || 
            triggerRule.contains('edgemart:');
        
        // Logic
        if (hasSalesforceObjects && !hasDataflowOrRecipeOrEdgemart) {
            runafter = 'The Salesforce local connection syncs';
        } 
        else if (!hasSalesforceObjects && hasDataflowOrRecipeOrEdgemart) {
            runafter = 'The selected recipes or dataflows runs';
        } 
        else if (hasSalesforceObjects && hasDataflowOrRecipeOrEdgemart) {
            runafter = 'The Salesforce local connection syncs and the selected recipes or dataflows runs';
        }
        
        if(hasDataflowOrRecipeOrEdgemart) {
            // Split triggerRule by ' AND ' to get all individual elements
            List<String> parts = triggerRule.split(' AND ');
            List<String> idList = new List<String>();
            
            for (String part : parts) {
                if (part.startsWith('edgemart:') || part.startsWith('recipe:') || part.startsWith('dataflow:')) {
                    // extract only the id after ":"
                    List<String> subParts = part.split(':');
                    if (subParts.size() > 1) {
                        idList.add(subParts[1]);
                    }
                }
            }
            ListofElements = String.join(idList, '; ');
        }
        
        return new List<String>{runafter, ListofElements};
            }
}