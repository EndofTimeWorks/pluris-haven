package works.endoftime.plurishaven;

import static org.junit.Assert.assertTrue;

import androidx.work.ListenableWorker;

import org.junit.Test;

public final class PlurisBackgroundWorkerTest {
    @Test
    public void transientFailureRetriesAtMostThreeRuns() {
        assertTrue(PlurisBackgroundWorker.retryOrFail(0)
                instanceof ListenableWorker.Result.Retry);
        assertTrue(PlurisBackgroundWorker.retryOrFail(1)
                instanceof ListenableWorker.Result.Retry);
        assertTrue(PlurisBackgroundWorker.retryOrFail(2)
                instanceof ListenableWorker.Result.Failure);
    }

    @Test
    public void failedDartJobStopsInsteadOfRetrying() {
        assertTrue(PlurisBackgroundWorker.resultForDartCompletion(false)
                instanceof ListenableWorker.Result.Failure);
        assertTrue(PlurisBackgroundWorker.resultForDartCompletion(true)
                instanceof ListenableWorker.Result.Success);
    }
}
