/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMADataflowJobMonitorScheduler
 * Author          : <YourName>
 * Created Date    : Apr 5, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Apr 5, 2026
 * Description     : This class implements for......
 *  
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Apr 5, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */

public class CRMADataflowJobMonitorScheduler implements Schedulable {

    private List<CRMADataflowJobMonitor.MonitorArgs> pendingJobs;

    public CRMADataflowJobMonitorScheduler(List<CRMADataflowJobMonitor.MonitorArgs> pendingJobs) {
        this.pendingJobs = pendingJobs;
    }

    public void execute(SchedulableContext context) {
        // Abort this one-time schedule so it doesn't linger
        System.abortJob(context.getTriggerId());

        // Now enqueue the actual monitor
        System.enqueueJob(new CRMADataflowJobMonitor(pendingJobs));
    }
}