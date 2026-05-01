/**
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 * Class Name      : CRMAScheduledExecutor
 * Author          : <YourName>
 * Created Date    : Feb 13, 2026
 * Last Modified By: <YourName>
 * Last Modified On: Feb 13, 2026
 * Description     : Schedules and coordinates all CRMA sync jobs on a recurring
 *                   basis, including asset sync, recipe sync, field inventory,
 *                   and field analyzer jobs.
 * Change History  :
 *  Date          │   Author     │   Change
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 *  Feb 13, 2026  │ <YourName>   │ Initial version
 * ――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――――
 */
public with sharing class CRMAScheduledExecutor implements Schedulable {

    /**
     * @description Schedulable entry point. Aborts this scheduled job after
     *              execution so it runs only once, then delegates to scheduleAllJobs()
     *              to queue all CRMA sync jobs.
     * @param sc The SchedulableContext provided by the platform.
     */
    public void execute(SchedulableContext sc) {
        System.abortJob(sc.getTriggerId());
        scheduleAllJobs();
    }

    /**
     * @description Schedules all four CRMA sync jobs at staggered intervals
     *              (1, 5, 10, and 15 minutes from now). Exits early if any of
     *              the jobs are already scheduled to prevent duplicates.
     */
    public static void scheduleAllJobs() {
        if (isAlreadyScheduled()) {
            return;
        }

        Datetime now = Datetime.now();

        String cronExp1 = getCronExpression(now.addMinutes(1));
        System.schedule('CRMAAssetSync_' + String.valueOf(now.getTime()),
                        cronExp1,
                        new CRMAAssetSyncScheduler());

        String cronExp2 = getCronExpression(now.addMinutes(5));
        System.schedule('CRMARecipeSync_' + String.valueOf(now.getTime()),
                        cronExp2,
                        new CRMARecipeNJobScheduler());

        String cronExp3 = getCronExpression(now.addMinutes(10));
        System.schedule('CRMADatasetFieldInventory_' + String.valueOf(now.getTime()),
                        cronExp3,
                        new CRMADatasetFieldInventory());

        String cronExp4 = getCronExpression(now.addMinutes(15));
        System.schedule('CRMAFieldAnalyzer_' + String.valueOf(now.getTime()),
                        cronExp4,
                        new CRMAFieldAnalyzer());
    }

    /**
     * @description Schedules this class to run weekly every Sunday at 2:00 AM
     *              using a fixed cron expression.
     */
    public static void scheduleWeekly() {
        String cronExp = '0 0 2 ? * SUN';
        System.schedule('CRMA Weekly Executor', cronExp, new CRMAScheduledExecutor());
    }

    /**
     * @description Aborts the weekly scheduled job named 'CRMA Weekly Executor'
     *              if it exists. Used to reset or remove the recurring schedule.
     */
    public static void abortweeklyScheduledJobs() {
        List<CronTrigger> scheduledJobs = [
            SELECT Id
            FROM CronTrigger
            WHERE CronJobDetail.Name = 'CRMA Weekly Executor'
            WITH SECURITY_ENFORCED
        ];

        for (CronTrigger job : scheduledJobs) {
            System.abortJob(job.Id);
        }
    }

    /**
     * @description Builds a one-time cron expression from the given Datetime,
     *              used to schedule jobs at a precise future moment.
     * @param dt The target Datetime to convert into a cron expression.
     * @return   A cron expression string representing the exact date and time.
     */
    private static String getCronExpression(Datetime dt) {
        return dt.second() + ' ' + dt.minute() + ' ' + dt.hour() + ' ' +
               dt.day() + ' ' + dt.month() + ' ? ' + dt.year();
    }

    /**
     * @description Queries CronTrigger to check whether any of the four CRMA
     *              sync jobs are already scheduled, preventing duplicate entries.
     * @return True if at least one matching scheduled job exists, false otherwise.
     */
    private static Boolean isAlreadyScheduled() {
        List<CronTrigger> scheduledJobs = [
            SELECT Id, CronJobDetail.Name
            FROM CronTrigger
            WHERE CronJobDetail.Name LIKE 'CRMAAssetSync_%'
               OR CronJobDetail.Name LIKE 'CRMARecipeSync_%'
               OR CronJobDetail.Name LIKE 'CRMADatasetFieldInventory_%'
               OR CronJobDetail.Name LIKE 'CRMAFieldAnalyzer_%'
            WITH SECURITY_ENFORCED
            LIMIT 1
        ];
        return !scheduledJobs.isEmpty();
    }
}