import DesktopCore
import Foundation

/// Downloads the macOS image. It is many gigabytes, so an interrupted download picks up where it stopped.
final class RestoreImageDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let bundle: DesktopBundle
    private let onProgress: @Sendable (_ received: Int64, _ total: Int64) -> Void

    // Only touched on the session's delegate queue, which is serial.
    private var continuation: CheckedContinuation<Void, Error>?
    private var outcome: Result<Void, Error>?
    private var moveResult: Result<Void, Error> = .success(())
    private var reportedBytes: Int64 = 0

    init(bundle: DesktopBundle, onProgress: @escaping @Sendable (Int64, Int64) -> Void) {
        self.bundle = bundle
        self.onProgress = onProgress
    }

    func download(from url: URL) async throws {
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let task = makeTask(in: session, url: url)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                session.delegateQueue.addOperation {
                    // A cancelled task can complete before anyone waits for it.
                    if let outcome = self.outcome { return continuation.resume(with: outcome) }
                    self.continuation = continuation
                    task.resume()
                }
            }
        } onCancel: {
            // The resume data arrives in the completion error, which saves it.
            task.cancel(byProducingResumeData: { _ in })
        }
    }

    private func makeTask(in session: URLSession, url: URL) -> URLSessionDownloadTask {
        guard let resumeData = try? Data(contentsOf: bundle.downloadResumeData) else { return session.downloadTask(with: url) }
        // Used at most once: if it turns out to be stale, the next try starts over.
        try? FileManager.default.removeItem(at: bundle.downloadResumeData)
        return session.downloadTask(withResumeData: resumeData)
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        // Called for every few kilobytes of a file of many gigabytes: report each 0.1% only.
        guard totalBytesWritten - reportedBytes >= totalBytesExpectedToWrite / 1000 else { return }
        reportedBytes = totalBytesWritten
        onProgress(totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // The file at `location` is gone once this returns.
        moveResult = Result {
            let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 200
            guard (200..<300).contains(status) else { throw DesktopError.downloadFailed(httpStatus: status) }
            try FileManager.default.moveItem(at: location, to: bundle.restoreImage)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let resumeData = (error as NSError?)?.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            try? resumeData.write(to: bundle.downloadResumeData)
        }
        let outcome = error.map { .failure($0) } ?? moveResult
        self.outcome = outcome
        continuation?.resume(with: outcome)
        continuation = nil
    }
}
