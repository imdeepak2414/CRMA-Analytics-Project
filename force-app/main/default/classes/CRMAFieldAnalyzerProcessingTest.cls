@IsTest
public class CRMAFieldAnalyzerProcessingTest {

    private class CRMAHttpMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);

            if (req.getEndpoint().contains('/wave/lenses/')) {
                res.setBody(getLensResponse());
            } else if (req.getEndpoint().contains('/wave/dashboards/')) {
                res.setBody(getDashboardResponse());
            } else if (req.getEndpoint().contains('/wave/recipes/')) {
                res.setBody(getRecipeResponse());
            } else {
                res.setBody('{}');
            }
            return res;
        }
    }

    private static List<CRMAFieldWrapper> buildFields() {
        return new List<CRMAFieldWrapper>{
            new CRMAFieldWrapper('Amount', 'Amount', 'Measure'),
            new CRMAFieldWrapper('StageName', 'Stage Name', 'Dimension')
        };
    }

    private static CRMADependencyWrapper buildDependencies() {
        CRMADependencyWrapper deps =
            new CRMADependencyWrapper(
                '0Fb000000000001',
                'Opportunity_Dataset',
                'Opportunity Dataset'
            );

        deps.addDependency('0FK000000000001', 'Sales Dashboard', 'Dashboard');
        deps.addDependency('0FK000000000002', 'Amount Lens', 'Lens');
        deps.addDependency('0FK000000000003', 'Opportunity Recipe', 'Recipe');

        return deps;
    }

    @IsTest
    static void testCRMAFieldAnalyzerQueueable() {
        Test.setMock(HttpCalloutMock.class, new CRMAHttpMock());

        Test.startTest();
        System.enqueueJob(
            new CRMAFieldAnalyzerProcessing(buildFields(), buildDependencies())
        );
        Test.stopTest();

        List<CRMA_Field_Analyzer__c> records =
            [SELECT Asset_Type__c, Used__c FROM CRMA_Field_Analyzer__c];

        System.assert(records.size() > 0);

        Boolean lensFound = false;
        Boolean dashboardFound = false;
        Boolean recipeFound = false;

        for (CRMA_Field_Analyzer__c rec : records) {
            System.assertEquals(true, rec.Used__c);

            if (rec.Asset_Type__c == 'Lens') lensFound = true;
            if (rec.Asset_Type__c == 'Dashboard') dashboardFound = true;
            if (rec.Asset_Type__c == 'Recipe') recipeFound = true;
        }

        System.assert(lensFound);
        System.assert(dashboardFound);
        System.assert(recipeFound);
    }

    private static String getLensResponse() {
        return JSON.serialize(new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' =>
                            'q = load "Opportunity"; ' +
                            'q = foreach q generate sum(Amount) as \'sum_Amount\';'
                    }
                },
                'widgets' => new Map<String, Object>{
                    'w1' => new Map<String, Object>{
                        'parameters' => new Map<String, Object>{
                            'columns' => new List<Object>{ 'sum_Amount' }
                        }
                    }
                }
            }
        });
    }

    private static String getDashboardResponse() {
        return JSON.serialize(new Map<String, Object>{
            'state' => new Map<String, Object>{
                'widgets' => new Map<String, Object>{
                    'w1' => new Map<String, Object>{
                        'parameters' => new Map<String, Object>{
                            'columns' => new List<Object>{ 'StageName' }
                        }
                    }
                }
            }
        });
    }

    private static String getRecipeResponse() {
        return JSON.serialize(new Map<String, Object>{
            'nodes' => new Map<String, Object>{
                'n1' => new Map<String, Object>{
                    'action' => 'load',
                    'parameters' => new Map<String, Object>{
                        'dataset' => new Map<String, Object>{
                            'name' => 'Opportunity_Dataset'
                        },
                        'fields' => new List<Object>{
                            'Amount',
                            'StageName'
                        }
                    }
                }
            }
        });
    }

    @IsTest
    static void testLensFilterFieldExtraction() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'filters' => new List<Object>{
                    new Map<String, Object>{
                        'fields' => new List<Object>{ 'StageName', 'Amount' }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('StageName'));
        System.assert(fields.contains('Amount'));
        System.assertEquals(2, fields.size());
    }

    @IsTest
    static void testParseLensQueryStringCoverage() {
        String encodedQuery =
            '{' +
                '"measures":[["sum","Amount"]],' +
                '"groups":["StageName","CloseDate"],' +
                '"filters":[["Stage_isUpdated",["1"],"in"]],' +
                '"order":[["Amount","asc"]]' +
            '}';

        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'query' => encodedQuery
                        }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('Amount'));
        System.assert(fields.contains('StageName'));
        System.assert(fields.contains('CloseDate'));
        System.assert(fields.contains('Stage_isUpdated'));
    }

    @IsTest
    static void testExtractSAQLMetadataFields() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    's1' => new Map<String, Object>{
                        'groups'  => new List<Object>{ 'StageName' },
                        'numbers' => new List<Object>{ 'sum_Amount' },
                        'strings' => new List<Object>{ 'Owner.Name' }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('StageName'));
        System.assert(fields.contains('sum_Amount'));
        System.assert(fields.contains('Amount'));
        System.assert(fields.contains('Owner.Name'));
    }

    @IsTest
    static void testParseStructuredQuery() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'sources' => new List<Object>{
                                new Map<String, Object>{
                                    'columns' => new List<Object>{
                                        new Map<String, Object>{
                                            'field' => new List<Object>{ 'sum', 'Revenue' }
                                        },
                                        new Map<String, Object>{
                                            'field' => 'StageName'
                                        }
                                    },
                                    'groups' => new List<Object>{ 'CloseDate' },
                                    'filters' => new List<Object>{
                                        new List<Object>{
                                            'IsClosed',
                                            new List<Object>{ 'true' },
                                            '='
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('Revenue'));
        System.assert(fields.contains('StageName'));
        System.assert(fields.contains('CloseDate'));
        System.assert(fields.contains('IsClosed'));
    }

    @IsTest
    static void testExtractOrderFields() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'orders' => new List<Object>{
                                new Map<String, Object>{
                                    'name' => 'Amount',
                                    'ascending' => true
                                }
                            }
                        }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('Amount'));
    }

    @IsTest
    static void testExtractSourceFilterFields() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'sourceFilters' => new Map<String, Object>{
                                'Opportunity_Dataset' => new Map<String, Object>{
                                    'filters' => new List<Object>{
                                        new List<Object>{
                                            'StageName',
                                            new List<Object>{ 'Closed Won' },
                                            '='
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assert(fields.contains('StageName'));
    }

    @IsTest
    static void testExtractFieldsFromQueryStringFallback() {
        String invalidQuery =
            'q = load Opportunity; ' +
            'q = group q by StageName; ' +
            'q = foreach q generate sum(Amount) as TotalAmount; ' +
            'q = filter q by Owner.Name == "Admin";';

        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'query' => invalidQuery
                        }
                    }
                }
            }
        };

        Set<String> fields =
            CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);

        System.assertEquals(false, fields.contains('load'));
        System.assertEquals(false, fields.contains('group'));
        System.assertEquals(false, fields.contains('sum'));
    }

    @IsTest
    static void testExtractAggregateFilterFields() {
        Map<String, Object> lensJson = new Map<String, Object>{
            'state' => new Map<String, Object>{
                'steps' => new Map<String, Object>{
                    'q1' => new Map<String, Object>{
                        'query' => new Map<String, Object>{
                            'aggregateFilters' => new List<Object>{
                                new List<Object>{
                                    'sum_Amount',
                                    new List<Object>{ '1000' },
                                    '>'
                                }
                            }
                        }
                    }
                }
            }
        };

        CRMAFieldAnalyzerProcessing.extractLensFields(lensJson);
    }
}