/**
* @File Name : CRMAFieldWrapper.cls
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

public class CRMAFieldWrapper {
    public String fieldApiName;
    public String fieldLabel;
    public String fieldType;
    
    public CRMAFieldWrapper(String fieldApiName, String fieldLabel, String fieldType) {
        this.fieldApiName = fieldApiName;
        this.fieldLabel = fieldLabel;
        this.fieldType = fieldType;
    }
}