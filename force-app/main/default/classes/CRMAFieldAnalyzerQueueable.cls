/**
* @File Name : CRMAFieldAnalyzerQueueable.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 14, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 14, 2025 |   | Initial Version
**/
public class CRMAFieldAnalyzerQueueable implements Queueable, Database.AllowsCallouts {
    
    private static final String API_VERSION = 'v62.0';
    private static final String NC = 'callout:CRMA_SF_API';
    private String datasetId;
    private String currentVersionId;
    private String datasetName;
    private String datasetLabel;
    
    public CRMAFieldAnalyzerQueueable(String datasetId, String currentVersionId, String datasetName, String datasetLabel) {
        this.datasetId = datasetId;
        this.currentVersionId = currentVersionId;
        this.datasetName = datasetName;
        this.datasetLabel = datasetLabel;
    }
    
    public void execute(QueueableContext context) {
        try {
            CRMADependencyWrapper dependencies = fetchDependencies();
            List<CRMAFieldWrapper> fields = fetchFields();
            
            if (!fields.isEmpty()) {
                System.enqueueJob(new CRMAFieldAnalyzerProcessing(fields, dependencies));
            }
            
        } catch (Exception e) {
            System.debug('Error in queueable for dataset ' + datasetId + ': ' + e.getMessage());
        }
    }
    
    private CRMADependencyWrapper fetchDependencies() {
        CRMADependencyWrapper wrapper = new CRMADependencyWrapper(datasetId, datasetName, datasetLabel);
        
        try {
            // String endpoint = URL.getOrgDomainUrl().toExternalForm() + 
            //     '/services/data/' + API_VERSION + '/wave/dependencies/' + datasetId;
            String endpoint = NC + 
                '/services/data/' + API_VERSION + '/wave/dependencies/' + datasetId;
            
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);
            
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if (res.getStatusCode() == 200) {
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                parseDependencies(wrapper, responseBody);
            }
        } catch (Exception e) {
            System.debug('Error fetching dependencies: ' + e.getMessage());
        }
        
        return wrapper;
    }
    
    private void parseDependencies(CRMADependencyWrapper wrapper, Map<String, Object> responseBody) {
        if (responseBody.containsKey('dashboards')) {
            Map<String, Object> dashboardsObj = (Map<String, Object>) responseBody.get('dashboards');
            if (dashboardsObj.containsKey('dependencies')) {
                List<Object> dashboardsList = (List<Object>) dashboardsObj.get('dependencies');
                for (Object obj : dashboardsList) {
                    Map<String, Object> dashboard = (Map<String, Object>) obj;
                    wrapper.addDependency(
                        (String) dashboard.get('id'),
                        (String) dashboard.get('name'),
                        (String) dashboard.get('type')
                    );
                }
            }
        }
        
        if (responseBody.containsKey('lenses')) {
            Map<String, Object> lensesObj = (Map<String, Object>) responseBody.get('lenses');
            if (lensesObj.containsKey('dependencies')) {
                List<Object> lensesList = (List<Object>) lensesObj.get('dependencies');
                for (Object obj : lensesList) {
                    Map<String, Object> lens = (Map<String, Object>) obj;
                    wrapper.addDependency(
                        (String) lens.get('id'),
                        (String) lens.get('name'),
                        (String) lens.get('type')
                    );
                }
            }
        }
        
        if (responseBody.containsKey('recipes')) {
            Map<String, Object> recipesObj = (Map<String, Object>) responseBody.get('recipes');
            if (recipesObj.containsKey('dependencies')) {
                List<Object> recipesList = (List<Object>) recipesObj.get('dependencies');
                for (Object obj : recipesList) {
                    Map<String, Object> recipe = (Map<String, Object>) obj;
                    wrapper.addDependency(
                        (String) recipe.get('id'),
                        (String) recipe.get('name'),
                        (String) recipe.get('type')
                    );
                }
            }
        }
    }
    
    private List<CRMAFieldWrapper> fetchFields() {
        List<CRMAFieldWrapper> fieldsList = new List<CRMAFieldWrapper>();
        
        try {
            // String endpoint = URL.getOrgDomainUrl().toExternalForm() + '/services/data/' + 
            //     API_VERSION + '/wave/datasets/' + datasetId + '/versions/' + currentVersionId;
            String endpoint = NC + '/services/data/' + 
                API_VERSION + '/wave/datasets/' + datasetId + '/versions/' + currentVersionId;
            
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');
            // req.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(120000);
            
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if (res.getStatusCode() == 200) {
                Map<String, Object> datasetJson = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                Map<String, Object> xmdMain = datasetJson.containsKey('xmdMain') 
                    ? (Map<String, Object>) datasetJson.get('xmdMain') : null;
                
                if (xmdMain != null) {
                    fieldsList.addAll(parseFields(xmdMain));
                }
            }
        } catch (Exception e) {
            System.debug('Error fetching fields: ' + e.getMessage());
        }
        
        return fieldsList;
    }
    
    // private List<CRMAFieldWrapper> parseFields(Map<String, Object> xmdMain) {
    //     List<CRMAFieldWrapper> fieldsList = new List<CRMAFieldWrapper>();
        
    //     List<String> sections = new List<String>{
    //         'dimensions', 'dates', 'derivedDimensions', 'derivedMeasures', 'measures', 'dimensionsMV'
    //     };
    //     List<String> types = new List<String>{
    //         'Dimensions', 'DateTime', 'Derived Dimensions', 'Derived Measures', 'Measures', 'Dimensions MV'
    //     };
        
    //     List<String> timeSuffixes = new List<String>{
    //         '_Year', '_Quarter', '_Month', '_Week', '_Day', '_Hour', '_Minute', '_Second'
    //     };
        
    //     for (Integer i = 0; i < sections.size(); i++) {
    //         String section = sections[i];
    //         String fieldType = types[i];
            
    //         List<Object> fields = (List<Object>) xmdMain.get(section);
    //         if (fields == null || fields.isEmpty()) continue;
            
    //         for (Object f : fields) {
    //             Map<String, Object> fm = (Map<String, Object>) f;
                
    //             String fieldApi;
    //             if (fieldType == 'DateTime' && fm.containsKey('fields')) {
    //                 Map<String, Object> fieldsDates = (Map<String, Object>) fm.get('fields');
    //                 fieldApi = (String) fieldsDates.get('fullField');
    //             } else {
    //                 fieldApi = (String) fm.get('field');
    //             }
                
    //             String fieldLabel = (String) fm.get('label');
                
    //             if (fieldType == 'Dimensions' && fieldApi != null) {
    //                 Boolean skip = false;
    //                 for (String suffix : timeSuffixes) {
    //                     if (fieldApi.containsIgnoreCase(suffix)) {
    //                         skip = true;
    //                         break;
    //                     }
    //                 }
    //                 if (skip) continue;
    //             }
                
    //             if (fieldType == 'Measures' && fieldApi != null && fieldApi.containsIgnoreCase('_epoch')) {
    //                 continue;
    //             }
                
    //             fieldsList.add(new CRMAFieldWrapper(fieldApi, fieldLabel, fieldType));
    //         }
    //     }
        
    //     return fieldsList;
    // }

    private List<CRMAFieldWrapper> parseFields(Map<String, Object> xmdMain) {
        List<CRMAFieldWrapper> fieldsList = new List<CRMAFieldWrapper>();
        Set<String> uniqueApis = new Set<String>();

        List<String> sections = new List<String>{
            'dimensions', 'dates', 'derivedDimensions', 'derivedMeasures', 'measures', 'dimensionsMV'
        };
        List<String> types = new List<String>{
            'Dimensions', 'DateTime', 'Derived Dimensions', 'Derived Measures', 'Measures', 'Dimensions MV'
        };

        List<String> timeSuffixes = new List<String>{
            '_Year', '_Quarter', '_Month', '_Week',
            '_Day', '_Hour', '_Minute', '_Second'
        };

        for (Integer i = 0; i < sections.size(); i++) {
            String section = sections[i];
            String fieldType = types[i];

            List<Object> fields = (List<Object>) xmdMain.get(section);
            if (fields == null || fields.isEmpty()) continue;

            for (Object f : fields) {
                Map<String, Object> fm = (Map<String, Object>) f;

                String fieldApi;
                if (fieldType == 'DateTime' && fm.containsKey('fields')) {
                    Map<String, Object> fieldsDates = (Map<String, Object>) fm.get('fields');
                    fieldApi = (String) fieldsDates.get('fullField');
                } else {
                    fieldApi = (String) fm.get('field');
                }

                if (String.isBlank(fieldApi)) continue;

                String fieldLabel = (String) fm.get('label');

                // Skip time-granularity fields
                Boolean skip = false;
                for (String suffix : timeSuffixes) {
                    if (fieldApi.toLowerCase().endsWith(suffix.toLowerCase())) {
                        skip = true;
                        break;
                    }
                }
                if (skip) continue;

                // Skip epoch measures
                if (fieldType == 'Measures' && fieldApi.toLowerCase().contains('_epoch')) {
                    continue;
                }

                // Deduplicate
                if (!uniqueApis.add(fieldApi.toLowerCase())) {
                    continue;
                }

                fieldsList.add(new CRMAFieldWrapper(fieldApi, fieldLabel, fieldType));
            }
        }

        return fieldsList;
    }


    // private List<CRMAFieldWrapper> parseFields(Map<String, Object> xmdMain) {
    //     List<CRMAFieldWrapper> fieldsList = new List<CRMAFieldWrapper>();

    //     List<String> sections = new List<String>{
    //         'dimensions', 'dates', 'derivedDimensions', 'derivedMeasures', 'measures', 'dimensionsMV'
    //     };
    //     List<String> types = new List<String>{
    //         'Dimensions', 'DateTime', 'Derived Dimensions', 'Derived Measures', 'Measures', 'Dimensions MV'
    //     };

    //     List<String> timeSuffixes = new List<String>{
    //         '_Year', '_Quarter', '_Month', '_Week', '_Day', '_Hour', '_Minute', '_Second'
    //     };

    //     Set<String> dateTypeFields = new Set<String>();

    //     List<Object> dateFields = (List<Object>) xmdMain.get('dates');
    //     if (dateFields != null) {
    //         for (Object f : dateFields) {
    //             Map<String, Object> fm = (Map<String, Object>) f;
    //             if (fm.containsKey('fields')) {
    //                 Map<String, Object> fieldsDates = (Map<String, Object>) fm.get('fields');
    //                 String fieldApi = (String) fieldsDates.get('fullField');
    //                 if (fieldApi != null) dateTypeFields.add(fieldApi.toLowerCase());
    //             }
    //         }
    //     }

    //     for (Integer i = 0; i < sections.size(); i++) {
    //         String section = sections[i];
    //         String fieldType = types[i];

    //         List<Object> fields = (List<Object>) xmdMain.get(section);
    //         if (fields == null || fields.isEmpty()) continue;

    //         for (Object f : fields) {
    //             Map<String, Object> fm = (Map<String, Object>) f;

    //             String fieldApi;
    //             if (fieldType == 'DateTime' && fm.containsKey('fields')) {
    //                 Map<String, Object> fieldsDates = (Map<String, Object>) fm.get('fields');
    //                 fieldApi = (String) fieldsDates.get('fullField');
    //             } else {
    //                 fieldApi = (String) fm.get('field');
    //             }
    //             if (fieldApi == null) continue;

    //             String fieldLabel = (String) fm.get('label');

    //             if (fieldType == 'Dimensions' && dateTypeFields.contains(fieldApi.toLowerCase())) {
    //                 continue;
    //             }

    //             // Skip time-suffix derived fields from dimensions
    //             if (fieldType == 'Dimensions') {
    //                 Boolean skip = false;
    //                 for (String suffix : timeSuffixes) {
    //                     if (fieldApi.toLowerCase().contains(suffix.toLowerCase())) {
    //                         skip = true;
    //                         break;
    //                     }
    //                 }
    //                 if (skip) continue;
    //             }

    //             // Skip epoch measures
    //             if (fieldType == 'Measures' && fieldApi.toLowerCase().contains('_epoch')) {
    //                 continue;
    //             }

    //             fieldsList.add(new CRMAFieldWrapper(fieldApi, fieldLabel, fieldType));
    //         }
    //     }

    //     return fieldsList;
    // }


}