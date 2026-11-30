import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import 'api/api_client.dart';
import 'notifications.dart';

/// Task name passed to WorkManager. Every job in this lab runs the same task.
const syncTaskName = 'mcs4302.sync';

/// Entry point that Android starts when a job is due.
///
/// It may run in a NEW isolate (or a new process, if Android killed the app),
/// so it must not rely on anything the UI created: it builds its own ApiClient
/// and initialises notifications itself. The pragma stops the compiler from
/// removing it, because nothing in the app calls it directly.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final jobId = inputData?['job_id'] as String? ?? 'unknown';
    final label = inputData?['label'] as String? ?? '?';
    debugPrint('[JOB] $jobId started on the device at ${DateTime.now()}');

    final api = ApiClient();
    try {
      // 1. TODO 4a (done): record that Android STARTED the worker, before any
      //    real work. Logged BEFORE the fetch so the server timestamp measures
      //    only Android's deferral (scheduled -> started), not the fetch time;
      //    it also proves the worker ran even if the fetch later fails.
      //    Own try/catch: a failed log must not stop the real job.
      try {
        await api.logJob(jobId: jobId, label: label, event: 'started');
      } catch (e) {
        debugPrint('[JOB] $jobId could not log started: $e');
      }
      // 2. The actual work: fetch from the backend.
      final items = await api.getItems();
      // 3. Record that the work FINISHED, using the server clock.
      await api.logJob(
          jobId: jobId, label: label, event: 'ran', detail: 'items=${items.length}');
      // 4. Tell the user. A failed notification must not fail the job.
      try {
        await Notifications.show(
          id: jobId.hashCode & 0x7fffffff,
          title: 'Items synced ($label)',
          body: '${items.length} items on the server',
        );
      } catch (e) {
        debugPrint('[JOB] $jobId notification failed: $e');
      }
      debugPrint('[JOB] $jobId finished');
      // TODO 4b (done): SUCCESS -> true: the work is complete, so WorkManager
      // marks the job succeeded and must not run it again.
      return true;
    } catch (e) {
      debugPrint('[JOB] $jobId failed: $e');
      // TODO 4b (done): FAILURE -> false: the sync did not happen, so
      // WorkManager should retry it later with backoff. Returning true would
      // hide the failure: the job would look finished, no 'ran' would ever
      // arrive, and the measurements would silently miss failed syncs.
      return false;
    } finally {
      api.close();
    }
  });
}

class BackgroundJobs {
  BackgroundJobs._();

  /// Call once in main(), before runApp().
  static Future<void> init() => Workmanager().initialize(callbackDispatcher);

  /// Asks Android to run one sync job no earlier than [delay] from now, when
  /// a network is available. [delay] is a MINIMUM, not a deadline: WorkManager
  /// runs deferrable work, and Doze and App Standby can postpone it further.
  static Future<String> scheduleSync(
    ApiClient api,
    String label, {
    Duration delay = const Duration(seconds: 60),
  }) async {
    final jobId = '$label-${DateTime.now().millisecondsSinceEpoch}';
    // 1. Register with Android FIRST. If this throws, nothing is logged, so
    //    the backend never shows a job that does not exist.
    await Workmanager().registerOneOffTask(
      jobId, // unique name
      syncTaskName,
      initialDelay: delay,
      constraints: Constraints(networkType: NetworkType.connected),
      inputData: {'job_id': jobId, 'label': label},
    );
    // 2. Then record the scheduling time on the server. The job cannot start
    //    before its minimum delay, so this log always arrives first. If the
    //    log fails, cancel the job so the two stay consistent.
    try {
      await api.logJob(
        jobId: jobId,
        label: label,
        event: 'scheduled',
        requestedDelaySeconds: delay.inSeconds.toDouble(),
      );
    } catch (e) {
      await Workmanager().cancelByUniqueName(jobId);
      rethrow;
    }
    debugPrint('[JOB] $jobId scheduled, minimum delay ${delay.inSeconds} s');
    return jobId;
  }

  static Future<void> cancelAll() => Workmanager().cancelAll();
}
