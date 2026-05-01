/**
* @File Name : CRMADependencyInfo.cls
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

public class CRMADependencyInfo {
    public String id;
    public String name;
    public String type;
    
    public CRMADependencyInfo(String id, String name, String type) {
        this.id = id;
        this.name = name;
        this.type = type;
    }
}