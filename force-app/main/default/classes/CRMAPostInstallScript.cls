/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMAPostInstallScript
 * Author          : <YourName>
 * Created Date    : Feb 19, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 19, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 19, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

global class CRMAPostInstallScript implements InstallHandler {
    global void onInstall(InstallContext context) {
        CRMALoadDataAfterDeploy.initialize();
        // System.enqueueJob(new CRMALoadDataAfterDeploy(UserInfo.getSessionId()));
        // // Schedule 5 mins after install — session will be valid by then
        // DateTime future = System.now().addMinutes(2);
        // String cron = '0 ' + future.minute() + ' ' + future.hour() +
        //               ' ' + future.day() + ' ' + future.month() +
        //               ' ? ' + future.year();
        // System.schedule('CRMA_Init_' + System.now().getTime(),
        //                 cron,
        //                 new CRMALoadDataAfterDeploy());
    }
}