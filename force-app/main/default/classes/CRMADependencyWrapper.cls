/**
* @File Name : CRMADependencyWrapper.cls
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
public class CRMADependencyWrapper {
    public String datasetId;
    public String datasetName;
    public String datasetLabel;
    private List<CRMADependencyInfo> dependencies;
    
    public CRMADependencyWrapper(String datasetId, String datasetName, String datasetLabel) {
        this.datasetId = datasetId;
        this.datasetName = datasetName;
        this.datasetLabel = datasetLabel;
        this.dependencies = new List<CRMADependencyInfo>();
    }
    
    public void addDependency(String id, String name, String type) {
        dependencies.add(new CRMADependencyInfo(id, name, type));
    }
    
    public Boolean hasDependencies() {
        return !dependencies.isEmpty();
    }
    
    public List<CRMADependencyInfo> getAllDependencies() {
        return dependencies;
    }
   
}