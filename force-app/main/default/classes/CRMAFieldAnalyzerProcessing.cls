/**
* @File Name : CRMAFieldAnalyzerProcessing.cls
* @Description : Updated with Lens field extraction support
* @Author :
* @Last Modified By :
* @Last Modified On : December 26, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 14, 2025 |   | Initial Version
* 1.1 | December 26, 2025 |   | Added Lens field extraction
**/

public class CRMAFieldAnalyzerProcessing implements Queueable, Database.AllowsCallouts {
    
    private static final String API_VERSION = 'v64.0';
    private static final Integer INSERT_BATCH_SIZE = 200;
    private static final String NC = 'callout:CRMA_SF_API';

    @TestVisible private List<CRMAFieldWrapper> fields;
    @TestVisible private CRMADependencyWrapper dependencies;
    @TestVisible private Integer startIndex;
    @TestVisible private Map<String, Set<String>> dashboardFieldsCache;
    @TestVisible private Map<String, Set<String>> lensFieldsCache;

    public static List<String> datasetsToProcess = new List<String>();

    public CRMAFieldAnalyzerProcessing(List<CRMAFieldWrapper> fields, CRMADependencyWrapper dependencies) {
        this(fields, dependencies, 0, new Map<String, Set<String>>(), new Map<String, Set<String>>());
    }

    private CRMAFieldAnalyzerProcessing(
        List<CRMAFieldWrapper> fields, 
        CRMADependencyWrapper dependencies, 
        Integer startIndex, 
        Map<String, Set<String>> dashboardFieldsCache,
        Map<String, Set<String>> lensFieldsCache
    ) {
        this.fields = fields;
        this.dependencies = dependencies;
        this.startIndex = startIndex;
        this.dashboardFieldsCache = dashboardFieldsCache;
        this.lensFieldsCache = lensFieldsCache != null ? lensFieldsCache : new Map<String, Set<String>>();
    }

    public void execute(QueueableContext context) {
        List<CRMA_Field_Analyzer__c> recordsToInsert = new List<CRMA_Field_Analyzer__c>();
        Integer endIndex = Math.min(startIndex + INSERT_BATCH_SIZE, fields.size());

        for (Integer i = startIndex; i < endIndex; i++) {
            CRMAFieldWrapper field = fields[i];
            if (dependencies.hasDependencies()) {
                for (CRMADependencyInfo dep : dependencies.getAllDependencies()) {
                    Boolean shouldCreateRecord = false;
                    
                    if (dep.type == 'Dashboard') {
                        Set<String> dashboardFields = fetchDashboardData(dep.id);
                        
                        if (dashboardFields.contains(field.fieldApiName) ||
                            dashboardFields.contains(field.fieldApiName.toLowerCase()) ||
                            dashboardFields.contains(field.fieldApiName.toUpperCase())) 
                        {
                            shouldCreateRecord = true;
                        }
                    }
                    else if(dep.type == 'Recipe') {
                        Set<String> recipeFields = fetchRecipeData(dep.id, dependencies.datasetName);
                        
                        if (recipeFields.contains(field.fieldApiName) ||
                            recipeFields.contains(field.fieldApiName.toLowerCase()) ||
                            recipeFields.contains(field.fieldApiName.toUpperCase())) 
                        {
                            shouldCreateRecord = true;
                        }
                    }
                    else if(dep.type == 'Lens') {
                        Set<String> lensFields = fetchLensData(dep.id);
                        
                        if (lensFields.contains(field.fieldApiName) ||
                            lensFields.contains(field.fieldApiName.toLowerCase()) ||
                            lensFields.contains(field.fieldApiName.toUpperCase())) 
                        {
                            shouldCreateRecord = true;
                        }
                    } 
                    else {
                        shouldCreateRecord = true;
                    }
                    
                    if (shouldCreateRecord) {
                        recordsToInsert.add(createRecord(field, dep, shouldCreateRecord));
                    }
                }
            }
        }

        if (!recordsToInsert.isEmpty()) {
            try {
                insert recordsToInsert;
                System.debug('Inserted ' + recordsToInsert.size() + ' records for dataset ' + dependencies.datasetName);
            } catch (Exception e) {
                System.debug('Error inserting records: ' + e.getMessage());
            }

            if (endIndex < fields.size()) {
                System.enqueueJob(new CRMAFieldAnalyzerProcessing(
                    fields, 
                    dependencies, 
                    endIndex, 
                    dashboardFieldsCache,
                    lensFieldsCache
                ));
            } else {
                System.debug('Completed field processing for dataset ' + dependencies.datasetName);
            }
        }
    }

    private CRMA_Field_Analyzer__c createRecord(CRMAFieldWrapper field, CRMADependencyInfo dep, Boolean isUsed) {
        return new CRMA_Field_Analyzer__c(
            Dataset_API_Name__c = dependencies.datasetName,
            Dataset_Human_Readable_Name__c = dependencies.datasetLabel,
            Field_API_Name__c = field.fieldApiName,
            Field_Human_Readable_Name__c = field.fieldLabel,
            Asset_Human_Readable_Name__c = dep != null ? dep.name : null,
            Asset_Unique_ID__c = dep != null ? dep.id : null,
            Asset_Type__c = dep != null ? dep.type : null,
            Used__c = isUsed
        );
    }

    // =====================================================================
    // LENS DATA FETCHING AND PARSING
    // =====================================================================
    
    /**
     * Fetch lens data with caching support
     */
    private Set<String> fetchLensData(String lensId) {
        if (lensFieldsCache.containsKey(lensId)) {
            return lensFieldsCache.get(lensId);
        }

        Set<String> fieldsInLens = new Set<String>();

        try {
            // String endpoint = URL.getOrgDomainUrl().toExternalForm() + 
            //                 '/services/data/' + API_VERSION + '/wave/lenses/' + lensId;
            String endpoint = NC + 
                            '/services/data/' + API_VERSION + '/wave/lenses/' + lensId;

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> lensJson = 
                    (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                fieldsInLens = extractLensFields(lensJson);
                lensFieldsCache.put(lensId, fieldsInLens);
                
                System.debug('Extracted ' + fieldsInLens.size() + ' fields from lens ' + lensId);
            } else {
                System.debug('Error fetching lens: ' + res.getStatusCode() + ' - ' + res.getBody());
            }

        } catch (Exception e) {
            System.debug('Lens fetch error for ' + lensId + ': ' + e.getMessage());
        }

        return fieldsInLens;
    }

    /**
     * Master method to extract all fields from lens JSON
     */
    public static Set<String> extractLensFields(Map<String, Object> lensJson) {
        Set<String> fields = new Set<String>();

        if (!lensJson.containsKey('state')) {
            return fields;
        }

        Map<String, Object> state = (Map<String, Object>) lensJson.get('state');

        // 1. Extract from filters (if any)
        extractLensFilterFields(state, fields);

        // 2. Extract from steps (queries)
        extractLensStepFields(state, fields);

        // 3. Extract from widgets (column mappings)
        extractLensWidgetFields(state, fields);

        return fields;
    }

    /**
     * Extract fields from lens-level filters
     */
    private static void extractLensFilterFields(Map<String, Object> state, Set<String> fields) {
        if (!state.containsKey('filters')) return;

        List<Object> filters = (List<Object>) state.get('filters');
        
        for (Object filterObj : filters) {
            if (filterObj instanceof Map<String, Object>) {
                Map<String, Object> filter = (Map<String, Object>) filterObj;
                
                // Extract field names from filter
                if (filter.containsKey('fields')) {
                    List<Object> filterFields = (List<Object>) filter.get('fields');
                    for (Object f : filterFields) {
                        fields.add(String.valueOf(f));
                    }
                }
            }
        }
    }

    /**
     * Extract fields from lens steps (queries)
     */
    private static void extractLensStepFields(Map<String, Object> state, Set<String> fields) {
        if (!state.containsKey('steps')) return;

        Map<String, Object> steps = (Map<String, Object>) state.get('steps');

        for (String stepName : steps.keySet()) {
            Object stepObj = steps.get(stepName);
            
            if (!(stepObj instanceof Map<String, Object>)) continue;
            
            Map<String, Object> step = (Map<String, Object>) stepObj;

            // CASE 1: SAQL query (plain string)
            if (step.containsKey('query') && step.get('query') instanceof String) {
                String saqlQuery = (String) step.get('query');
                parseSAQLQuery(saqlQuery, fields);
            }
            
            // CASE 2: JSON query object
            if (step.containsKey('query') && step.get('query') instanceof Map<String, Object>) {
                Map<String, Object> query = (Map<String, Object>) step.get('query');
                
                // FORMAT 1: Encoded query string (aggregateflex format)
                if (query.containsKey('query') && query.get('query') instanceof String) {
                    String queryStr = String.valueOf(query.get('query'));
                    parseLensQueryString(queryStr, fields);
                }
                
                // FORMAT 2: Structured query with sources (new format)
                if (query.containsKey('sources')) {
                    parseStructuredQuery(query, fields);
                }
                
                // Extract from orders
                if (query.containsKey('orders')) {
                    extractOrderFields(query, fields);
                }
                
                // Extract from sourceFilters
                if (query.containsKey('sourceFilters')) {
                    extractSourceFilterFields(query, fields);
                }
            }
            
            // CASE 3: Extract from groups/numbers/strings (SAQL metadata)
            if (step.containsKey('groups')) {
                extractSAQLMetadataFields(step, fields);
            }
        }
    }

    /**
     * Parse the encoded JSON query string to extract fields
     * Handles format: {"measures":[[...]],"groups":[...],"filters":[[...]]}
     */
    private static void parseLensQueryString(String queryStr, Set<String> fields) {
        if (String.isBlank(queryStr)) return;

        try {
            // Decode HTML entities: &quot; -> "
            String decodedQuery = queryStr.replace('&quot;', '"');
            
            Map<String, Object> queryMap = (Map<String, Object>) JSON.deserializeUntyped(decodedQuery);

            // 1. Extract MEASURES
            // Format: [["count","*"], ["sum","Amount"]]
            if (queryMap.containsKey('measures')) {
                Object measuresObj = queryMap.get('measures');
                
                if (measuresObj instanceof List<Object>) {
                    List<Object> measures = (List<Object>) measuresObj;
                    
                    for (Object measureObj : measures) {
                        if (measureObj instanceof List<Object>) {
                            List<Object> measureDetails = (List<Object>) measureObj;
                            
                            // measureDetails = ["count", "*"] or ["sum", "Amount"]
                            if (measureDetails.size() > 1) {
                                String fieldName = String.valueOf(measureDetails[1]);
                                
                                // Skip wildcard (*)
                                if (fieldName != '*' && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            }
                        }
                    }
                }
            }

            // 2. Extract GROUPS (dimensions)
            // Format: ["StageNamePrev", "StageName"]
            if (queryMap.containsKey('groups')) {
                Object groupsObj = queryMap.get('groups');
                
                if (groupsObj instanceof List<Object>) {
                    List<Object> groups = (List<Object>) groupsObj;
                    
                    for (Object grp : groups) {
                        String fieldName = String.valueOf(grp);
                        if (String.isNotBlank(fieldName) && fieldName != 'null') {
                            fields.add(fieldName);
                        }
                    }
                }
            }

            // 3. Extract FILTERS
            // Format: [["Stage_isUpdated", ["1"], "in"]]
            if (queryMap.containsKey('filters')) {
                Object filtersObj = queryMap.get('filters');
                
                if (filtersObj instanceof List<Object>) {
                    List<Object> filters = (List<Object>) filtersObj;
                    
                    for (Object filterObj : filters) {
                        if (filterObj instanceof List<Object>) {
                            List<Object> filterDetails = (List<Object>) filterObj;
                            
                            // First element is the field name
                            if (filterDetails.size() > 0) {
                                String fieldName = String.valueOf(filterDetails[0]);
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            }
                        }
                    }
                }
            }

            // 4. Extract ORDER BY (if present)
            // Format: [["FieldName", "asc"]] OR [["FieldName", {"ascending": false}]]
            if (queryMap.containsKey('order')) {
                Object orderObj = queryMap.get('order');
                
                if (orderObj instanceof List<Object>) {
                    List<Object> orders = (List<Object>) orderObj;
                    
                    for (Object ord : orders) {
                        if (ord instanceof List<Object>) {
                            List<Object> orderDetails = (List<Object>) ord;
                            
                            if (orderDetails.size() > 0) {
                                String fieldName = String.valueOf(orderDetails[0]);
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            }
                        } else if (ord instanceof String) {
                            // Sometimes order might be just a field name
                            String fieldName = (String) ord;
                            if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                fields.add(fieldName);
                            }
                        }
                    }
                }
            }

        } catch (Exception e) {
            System.debug('Error parsing lens query string: ' + e.getMessage());
            
            // Fallback: use generic field extraction
            extractFieldsFromQueryString(queryStr, fields);
        }
    }

    /**
     * Extract fields from aggregateFilters section (HAVING clause filters)
     * Format: [["A", [1], ">"]] where A is a computed measure
     */
    private static void extractAggregateFilterFields(Map<String, Object> query, Set<String> fields) {
        Object aggregateFiltersObj = query.get('aggregateFilters');
        
        if (!(aggregateFiltersObj instanceof List<Object>)) return;
        
        List<Object> aggregateFilters = (List<Object>) aggregateFiltersObj;
        
        for (Object filterObj : aggregateFilters) {
            if (filterObj instanceof List<Object>) {
                List<Object> filterDetails = (List<Object>) filterObj;
                
                // First element is the field/measure name
                if (filterDetails.size() > 0) {
                    String fieldName = String.valueOf(filterDetails[0]);
                    if (String.isNotBlank(fieldName) && fieldName != 'null') {
                        fields.add(fieldName);
                        
                        // Extract base field from computed measures
                        // e.g., "A" might be a reference to "count_*"
                        // But we still want to capture it
                        extractBaseFieldFromComputed(fieldName, fields);
                    }
                }
            }
        }
    }

    /**
     * Parse SAQL (Salesforce Analytics Query Language) query
     * Extracts field names from load, filter, group, foreach, and other SAQL statements
     */
    private static void parseSAQLQuery(String saqlQuery, Set<String> fields) {
        if (String.isBlank(saqlQuery)) return;
        
        try {
            // Decode HTML entities
            String decodedQuery = saqlQuery
                .replace('&quot;', '"')
                .replace('&#39;', '\'')
                .replace('&amp;', '&')
                .replace('&lt;', '<')
                .replace('&gt;', '>');
            
            System.debug('Parsing SAQL Query (first 500 chars): ' + decodedQuery.substring(0, Math.min(500, decodedQuery.length())));
            
            // Extract fields from various SAQL patterns
            
            // 1. Extract from single-quoted field references: 'FieldName'
            Pattern singleQuotePattern = Pattern.compile('\'([A-Za-z0-9_\\.]+)\'');
            Matcher singleQuoteMatcher = singleQuotePattern.matcher(decodedQuery);
            while (singleQuoteMatcher.find()) {
                String fieldName = singleQuoteMatcher.group(1);
                // Filter out SAQL keywords and non-field patterns
                if (!isSAQLKeyword(fieldName) && isLikelyFieldName(fieldName)) {
                    fields.add(fieldName);
                }
            }
            
            // 2. Extract computed fields from 'as' clauses: as 'sum_Amount'
            Pattern asPattern = Pattern.compile('as\\s+\'([A-Za-z0-9_\\.]+)\'');
            Matcher asMatcher = asPattern.matcher(decodedQuery);
            while (asMatcher.find()) {
                String fieldName = asMatcher.group(1);
                if (!isSAQLKeyword(fieldName)) {
                    fields.add(fieldName);
                    // Also extract base field from computed names
                    extractBaseFieldFromComputed(fieldName, fields);
                }
            }
            
            // 3. Extract from sum(), count(), avg(), etc.: sum('Amount')
            Pattern aggPattern = Pattern.compile('(sum|count|avg|min|max|first|last|unique)\\s*\\(\\s*\'([A-Za-z0-9_\\.]+)\'\\s*\\)');
            Matcher aggMatcher = aggPattern.matcher(decodedQuery);
            while (aggMatcher.find()) {
                String fieldName = aggMatcher.group(2);
                if (!isSAQLKeyword(fieldName)) {
                    fields.add(fieldName);
                }
            }
            
            // 4. Extract from load statement: load "dataset_name"
            // (This extracts the dataset name, which might be useful)
            Pattern loadPattern = Pattern.compile('load\\s+"([A-Za-z0-9_]+)"');
            Matcher loadMatcher = loadPattern.matcher(decodedQuery);
            while (loadMatcher.find()) {
                String datasetName = loadMatcher.group(1);
                System.debug('Found dataset reference: ' + datasetName);
            }
            
            // 5. Extract from date() function: date('Year', 'Month', 'Day')
            Pattern datePattern = Pattern.compile('date\\s*\\(\\s*\'([A-Za-z0-9_\\.]+)\'');
            Matcher dateMatcher = datePattern.matcher(decodedQuery);
            while (dateMatcher.find()) {
                String fieldName = dateMatcher.group(1);
                fields.add(fieldName);
            }
            
        } catch (Exception e) {
            System.debug('Error parsing SAQL query: ' + e.getMessage());
            // Fallback to generic field extraction
            extractFieldsFromQueryString(saqlQuery, fields);
        }
    }
    
    /**
     * Check if a string is a SAQL keyword (to avoid false positives)
     */
    private static Boolean isSAQLKeyword(String word) {
        Set<String> keywords = new Set<String>{
            'load', 'filter', 'group', 'foreach', 'generate', 'union', 'order',
            'by', 'as', 'in', 'asc', 'desc', 'sum', 'count', 'avg', 'min', 'max',
            'first', 'last', 'date', 'unique', 'result', 'results', 'and', 'or',
            'not', 'true', 'false', 'null', 'Current', 'ago', 'month', 'months',
            'year', 'years', 'day', 'days', 'week', 'weeks'
        };
        return keywords.contains(word.toLowerCase());
    }
    
    /**
     * Check if a string looks like a field name (contains underscore or dot)
     */
    private static Boolean isLikelyFieldName(String word) {
        return word.contains('_') || word.contains('.');
    }
    
    /**
     * Extract fields from SAQL metadata (groups, numbers, strings)
     */
    private static void extractSAQLMetadataFields(Map<String, Object> step, Set<String> fields) {
        // Extract from 'groups' array
        if (step.containsKey('groups')) {
            Object groupsObj = step.get('groups');
            if (groupsObj instanceof List<Object>) {
                List<Object> groups = (List<Object>) groupsObj;
                for (Object grp : groups) {
                    String fieldName = String.valueOf(grp);
                    if (String.isNotBlank(fieldName) && fieldName != 'null') {
                        fields.add(fieldName);
                    }
                }
            }
        }
        
        // Extract from 'numbers' array (numeric measure fields)
        if (step.containsKey('numbers')) {
            Object numbersObj = step.get('numbers');
            if (numbersObj instanceof List<Object>) {
                List<Object> numbers = (List<Object>) numbersObj;
                for (Object num : numbers) {
                    String fieldName = String.valueOf(num);
                    if (String.isNotBlank(fieldName) && fieldName != 'null') {
                        fields.add(fieldName);
                        extractBaseFieldFromComputed(fieldName, fields);
                    }
                }
            }
        }
        
        // Extract from 'strings' array (string dimension fields)
        if (step.containsKey('strings')) {
            Object stringsObj = step.get('strings');
            if (stringsObj instanceof List<Object>) {
                List<Object> strings = (List<Object>) stringsObj;
                for (Object str : strings) {
                    String fieldName = String.valueOf(str);
                    if (String.isNotBlank(fieldName) && fieldName != 'null') {
                        fields.add(fieldName);
                    }
                }
            }
        }
    }

    /**
     * Parse structured query format (sources with columns and groups)
     * Format: {"sources": [{"columns": [...], "groups": [...], "filters": [...]}]}
     */
    private static void parseStructuredQuery(Map<String, Object> query, Set<String> fields) {
        Object sourcesObj = query.get('sources');
        
        if (!(sourcesObj instanceof List<Object>)) return;
        
        List<Object> sources = (List<Object>) sourcesObj;
        
        for (Object sourceObj : sources) {
            if (!(sourceObj instanceof Map<String, Object>)) continue;
            
            Map<String, Object> source = (Map<String, Object>) sourceObj;
            
            // 1. Extract from columns
            if (source.containsKey('columns')) {
                Object columnsObj = source.get('columns');
                
                if (columnsObj instanceof List<Object>) {
                    List<Object> columns = (List<Object>) columnsObj;
                    
                    for (Object colObj : columns) {
                        if (!(colObj instanceof Map<String, Object>)) continue;
                        
                        Map<String, Object> column = (Map<String, Object>) colObj;
                        
                        // Extract field from column
                        // Format: {"field": ["count", "*"], "name": "A"}
                        // OR: {"field": "FieldName", "name": "B"}
                        if (column.containsKey('field')) {
                            Object fieldObj = column.get('field');
                            
                            if (fieldObj instanceof String) {
                                String fieldName = (String) fieldObj;
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            } else if (fieldObj instanceof List<Object>) {
                                List<Object> fieldArr = (List<Object>) fieldObj;
                                // Format: ["count", "*"] or ["sum", "Amount"]
                                if (fieldArr.size() > 1) {
                                    String fieldName = String.valueOf(fieldArr[1]);
                                    if (fieldName != '*' && fieldName != 'null') {
                                        fields.add(fieldName);
                                    }
                                }
                            }
                        }
                        
                        // Extract from formula if present
                        if (column.containsKey('formula')) {
                            String formula = String.valueOf(column.get('formula'));
                            extractFieldsFromQueryString(formula, fields);
                        }
                    }
                }
            }
            
            // 2. Extract from groups (dimensions)
            if (source.containsKey('groups')) {
                Object groupsObj = source.get('groups');
                
                if (groupsObj instanceof List<Object>) {
                    List<Object> groups = (List<Object>) groupsObj;
                    
                    for (Object grp : groups) {
                        String fieldName = String.valueOf(grp);
                        if (String.isNotBlank(fieldName) && fieldName != 'null') {
                            fields.add(fieldName);
                        }
                    }
                }
            }
            
            // 3. Extract from filters
            if (source.containsKey('filters')) {
                Object filtersObj = source.get('filters');
                
                if (filtersObj instanceof List<Object>) {
                    List<Object> filters = (List<Object>) filtersObj;
                    
                    for (Object filterObj : filters) {
                        if (filterObj instanceof List<Object>) {
                            List<Object> filterDetails = (List<Object>) filterObj;
                            
                            if (filterDetails.size() > 0) {
                                String fieldName = String.valueOf(filterDetails[0]);
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    
    /**
     * Extract fields from orders section
     * Format: [{"name": "FieldName", "ascending": true}, ...]
     */
    private static void extractOrderFields(Map<String, Object> query, Set<String> fields) {
        Object ordersObj = query.get('orders');
        
        if (!(ordersObj instanceof List<Object>)) return;
        
        List<Object> orders = (List<Object>) ordersObj;
        
        for (Object orderObj : orders) {
            if (!(orderObj instanceof Map<String, Object>)) continue;
            
            Map<String, Object> order = (Map<String, Object>) orderObj;
            
            if (order.containsKey('name')) {
                String fieldName = String.valueOf(order.get('name'));
                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                    fields.add(fieldName);
                }
            }
        }
    }
    
    /**
     * Extract fields from sourceFilters section
     * Format: {"DatasetName": {"filters": [["FieldName", ["value"], "operator"]]}}
     */
    private static void extractSourceFilterFields(Map<String, Object> query, Set<String> fields) {
        Object sourceFiltersObj = query.get('sourceFilters');
        
        if (!(sourceFiltersObj instanceof Map<String, Object>)) return;
        
        Map<String, Object> sourceFilters = (Map<String, Object>) sourceFiltersObj;
        
        for (String datasetName : sourceFilters.keySet()) {
            Object datasetFilterObj = sourceFilters.get(datasetName);
            
            if (!(datasetFilterObj instanceof Map<String, Object>)) continue;
            
            Map<String, Object> datasetFilter = (Map<String, Object>) datasetFilterObj;
            
            if (datasetFilter.containsKey('filters')) {
                Object filtersObj = datasetFilter.get('filters');
                
                if (filtersObj instanceof List<Object>) {
                    List<Object> filters = (List<Object>) filtersObj;
                    
                    for (Object filterObj : filters) {
                        if (filterObj instanceof List<Object>) {
                            List<Object> filterDetails = (List<Object>) filterObj;
                            
                            if (filterDetails.size() > 0) {
                                String fieldName = String.valueOf(filterDetails[0]);
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /**
     * Extract fields from lens widget column mappings
     */
    private static void extractLensWidgetFields(Map<String, Object> state, Set<String> fields) {
        if (!state.containsKey('widgets')) return;

        Map<String, Object> widgets = (Map<String, Object>) state.get('widgets');

        for (String widgetName : widgets.keySet()) {
            Object widgetObj = widgets.get(widgetName);
            
            if (!(widgetObj instanceof Map<String, Object>)) continue;
            
            Map<String, Object> widget = (Map<String, Object>) widgetObj;

            if (!widget.containsKey('parameters')) continue;

            Map<String, Object> params = (Map<String, Object>) widget.get('parameters');

            // Extract from columnMap (matrix charts, bubble charts, etc.)
            // Format: {"r": ["count"], "color": ["count"], "x": ["StageName"], "y": ["StageNamePrev"]}
            if (params.containsKey('columnMap')) {
                Object columnMapObj = params.get('columnMap');
                
                if (columnMapObj instanceof Map<String, Object>) {
                    Map<String, Object> columnMap = (Map<String, Object>) columnMapObj;
                    
                    System.debug('Processing columnMap keys: ' + columnMap.keySet());
                    
                    for (String mapType : columnMap.keySet()) {
                        Object columnValue = columnMap.get(mapType);
                        
                        System.debug('Processing mapType: ' + mapType + ' with value: ' + columnValue);
                        
                        if (columnValue instanceof List<Object>) {
                            List<Object> columns = (List<Object>) columnValue;
                            
                            for (Object col : columns) {
                                String fieldName = String.valueOf(col);
                                System.debug('Found field in columnMap: ' + fieldName);
                                
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                    
                                    // Extract base field from computed fields
                                    // e.g., "sum_Amount" -> "Amount", "sum_Stage.IsPushed" -> "Stage.IsPushed"
                                    extractBaseFieldFromComputed(fieldName, fields);
                                }
                            }
                        }
                    }
                }
            }

            // Extract from columns array (table widgets)
            if (params.containsKey('columns')) {
                Object columnsObj = params.get('columns');
                
                if (columnsObj instanceof List<Object>) {
                    List<Object> columns = (List<Object>) columnsObj;
                    
                    for (Object col : columns) {
                        if (col instanceof String) {
                            String fieldName = (String) col;
                            fields.add(fieldName);
                            
                            // Extract base field from computed fields
                            extractBaseFieldFromComputed(fieldName, fields);
                        } else if (col instanceof Map<String, Object>) {
                            Map<String, Object> colMap = (Map<String, Object>) col;
                            
                            if (colMap.containsKey('field')) {
                                String fieldName = String.valueOf(colMap.get('field'));
                                if (String.isNotBlank(fieldName) && fieldName != 'null') {
                                    fields.add(fieldName);
                                    extractBaseFieldFromComputed(fieldName, fields);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // EXISTING METHODS (Dashboard, Recipe, etc.)
    // =====================================================================

    private Set<String> fetchDashboardData(String dashboardId) {
        if (dashboardFieldsCache.containsKey(dashboardId)) {
            return dashboardFieldsCache.get(dashboardId);
        }

        Set<String> fieldsInDashboard = new Set<String>();

        try {
            // String endpoint = URL.getOrgDomainUrl().toExternalForm() + 
            //                 '/services/data/' + API_VERSION + '/wave/dashboards/' + dashboardId;
            String endpoint = NC + 
                            '/services/data/' + API_VERSION + '/wave/dashboards/' + dashboardId;

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> dashboardJson =
                    (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                fieldsInDashboard = extractFields(dashboardJson);
                dashboardFieldsCache.put(dashboardId, fieldsInDashboard);
            } else {
                System.debug('Error fetching dashboard: ' + res.getStatusCode());
            }

        } catch (Exception e) {
            System.debug('Dashboard fetch error: ' + e.getMessage());
        }

        return fieldsInDashboard;
    }

    public static Set<String> extractFields(Map<String, Object> dashboardJson) {
        Set<String> fields = new Set<String>();
        extractFilterFields(dashboardJson, fields);
        extractStepFields(dashboardJson, fields);
        extractWidgetFields(dashboardJson, fields);
        return fields;
    }

    private static void extractFilterFields(Map<String,Object> json, Set<String> fields) {
        if(json.containsKey('state')){
            Map<String,Object> state = (Map<String,Object>)json.get('state');
            if(state.containsKey('filters')){
                List<Object> filters = (List<Object>)state.get('filters');
                for(Object f : filters){
                    Map<String,Object> filterObj = (Map<String,Object>)f;
                    if(filterObj.containsKey('fields')){
                        List<Object> flist = (List<Object>)filterObj.get('fields');
                        for(Object fo : flist){
                            fields.add(String.valueOf(fo));
                        }
                    }
                }
            }
        }
    }

    private static void extractStepFields(Map<String,Object> json, Set<String> fields) {
        if (!json.containsKey('state')) return;

        Map<String,Object> state = (Map<String,Object>)json.get('state');
        if (!state.containsKey('steps')) return;

        Map<String,Object> steps = (Map<String,Object>)state.get('steps');

        for (String stepName : steps.keySet()) {
            Map<String,Object> step = (Map<String,Object>)steps.get(stepName);
            if (!step.containsKey('query')) continue;

            Object query = step.get('query');

            if (query instanceof Map<String,Object>) {
                Map<String,Object> qmap = (Map<String,Object>)query;

                if (qmap.containsKey('query')) {
                    extractFieldsFromQueryString(String.valueOf(qmap.get('query')), fields);
                }

                if (qmap.containsKey('sources')) {
                    List<Object> sources = (List<Object>)qmap.get('sources');

                    for (Object so : sources) {
                        Map<String,Object> src = (Map<String,Object>)so;

                        if (src.containsKey('columns')) {
                            List<Object> cols = (List<Object>)src.get('columns');

                            for (Object col : cols) {
                                Map<String,Object> colMap = (col instanceof Map<String,Object>) ? (Map<String,Object>)col : null;
                                if (colMap == null) continue;

                                if (colMap.containsKey('field')) {
                                    Object v = colMap.get('field');

                                    if (v instanceof String)
                                        fields.add((String)v);

                                    if (v instanceof List<Object>) {
                                        List<Object> arr = (List<Object>)v;
                                        if (arr.size() > 1)
                                            fields.add(String.valueOf(arr[1]));
                                    }
                                }
                                if (colMap.containsKey('formula')) {
                                    extractFieldsFromQueryString(String.valueOf(colMap.get('formula')), fields);
                                }
                            }
                        }
                    }
                }
            }

            if (query instanceof String) {
                extractFieldsFromQueryString((String)query, fields);
            }
        }
    }

    private static void extractWidgetFields(Map<String,Object> json, Set<String> fields) {
        if (!json.containsKey('state')) return;

        Map<String,Object> state = (Map<String,Object>)json.get('state');
        if (!state.containsKey('widgets')) return;

        Map<String,Object> widgets = (Map<String,Object>)state.get('widgets');

        for (String wName : widgets.keySet()) {
            Map<String,Object> widget = (Map<String,Object>)widgets.get(wName);

            if (widget.containsKey('parameters')) {
                Map<String,Object> params = (Map<String,Object>)widget.get('parameters');

                if (params.containsKey('columns')) {
                    List<Object> cols = (List<Object>)params.get('columns');
                    for (Object o : cols) {
                        fields.add(String.valueOf(o));
                    }
                }
            }
        }
    }

    private static void extractFieldsFromQueryString(String q, Set<String> fields) {
        List<String> possibleFields = (List<String>)q.split('[^A-Za-z0-9_.]');

        for(String token : possibleFields){
            if(token.contains('_') || token.contains('.')){
                if(
                    !token.isNumeric() &&
                    token.length() > 2 &&
                    !token.contains('load') &&
                    !token.contains('group') &&
                    !token.contains('filter') &&
                    !token.contains('as') &&
                    !token.contains('sum')
                ){
                    fields.add(token);
                }
            }
        }
    }

    public static Set<String> fetchRecipeData(String recipeId, String datasetApiName) {
        String endpoint = '/services/data/v62.0/wave/recipes/' + recipeId + '/file';

        HttpRequest req = new HttpRequest();
        // req.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + endpoint);
        req.setEndpoint(NC + endpoint);
        req.setMethod('GET');
        // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        req.setHeader('Content-Type', 'application/json');

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            System.debug('Recipe API failed: ' + res.getBody());
            return new Set<String>();
        }

        return extractDatasetFieldsOfRecipe(res.getBody(), datasetApiName);
    }

    private static Set<String> extractDatasetFieldsOfRecipe(String jsonResponse, String datasetApiName) {
        Set<String> recipeFields = new Set<String>();

        Map<String, Object> root =
            (Map<String, Object>) JSON.deserializeUntyped(jsonResponse);

        if (!root.containsKey('nodes')) {
            return recipeFields;
        }

        Map<String, Object> nodes =
            (Map<String, Object>) root.get('nodes');

        for (String nodeKey : nodes.keySet()) {
            Map<String, Object> node =
                (Map<String, Object>) nodes.get(nodeKey);

            if ((String) node.get('action') != 'load') {
                continue;
            }

            Map<String, Object> parameters =
                (Map<String, Object>) node.get('parameters');

            if (parameters == null || !parameters.containsKey('dataset')) {
                continue;
            }

            Map<String, Object> dataset =
                (Map<String, Object>) parameters.get('dataset');

            String datasetName = (String) dataset.get('name');

            if (datasetName == datasetApiName) {
                List<Object> fields =
                    (List<Object>) parameters.get('fields');

                if (fields != null) {
                    for (Object f : fields) {
                        recipeFields.add((String) f);
                    }
                }
            }
        }

        return recipeFields;
    }
    
    /**
     * Extract base field name from computed fields
     * Examples:
     * - "sum_Amount" -> "Amount"
     * - "count_*" -> skip
     * - "avg_Revenue" -> "Revenue"
     * - "sum_Stage.IsPushed" -> "Stage.IsPushed"
     */
    private static void extractBaseFieldFromComputed(String fieldName, Set<String> fields) {
        if (String.isBlank(fieldName)) return;
        
        // Check if field starts with aggregation function
        List<String> aggregations = new List<String>{'sum_', 'count_', 'avg_', 'min_', 'max_', 'unique_'};
        
        for (String agg : aggregations) {
            if (fieldName.toLowerCase().startsWith(agg)) {
                String baseField = fieldName.substring(agg.length());
                
                // Skip wildcard and empty strings
                if (baseField != '*' && String.isNotBlank(baseField) && baseField != 'null') {
                    fields.add(baseField);
                }
                return;
            }
        }
    }

}