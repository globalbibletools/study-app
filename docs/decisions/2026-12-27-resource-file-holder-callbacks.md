# Resource Handles and File-change Callbacks

- Date: 2026-12-27
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Long-lived resource consumers such as `BibleRepository` keep SQLite database
handles open for resource files. Deleting or replacing a file while a handle is
open is unsafe, and post-hoc `ResourceService` change listeners run only after
the file has already been removed or swapped. `ResourceService` needs a way to
ask holders to close before it mutates a resource file.

# Decisions

**Long-lived file access uses a `ResourceHandle`.** A `ResourceHandle`
contains the resolved file path and a `close` function that unregisters it.
`getResourceHandle` requires an `onChange` callback alongside the resource type
and id. `getResourceLocalPath` remains the stateless path lookup for short-lived
uses such as streaming audio URLs and existence checks.

**The change callback receives the handle being torn down.** Both delete and
replace notify the same way: the calling code closes the system built on the
handle and lets `ResourceService` finish the mutation. Handles are matched by
object identity, and calling `handle.close()` removes the exact handle.

**Deletion and replacement block until handles close.** `ResourceService`
serializes file-path acquisition, deletion, and replacement per resource key.
Before deleting or swapping a resource file it awaits every registered
`onChange` callback, so callers close their handles before the mutation and new
path acquisition waits until the mutation finishes. Callback failures are
logged and do not prevent other handles from closing.

**A non-releasing handle aborts the mutation.** Change waits are bounded by a
configurable timeout (10 seconds by default). If any callback has not settled
when the timeout expires, `ResourceInUseException` is thrown and the resource
file and install state are left untouched.

**Replacement fires the same callback as deletion.** `downloadResource` passes
a replacement hook to `DownloadService.downloadZip` that notifies handles and
swaps the destination file inside the same serialized resource operation.
Manifest refresh only updates catalog metadata and never swaps files, so it
does not notify handles.

**Repositories own their handle registration.** `BibleRepository` and
`GlossRepository` request a `ResourceHandle` when opening a database, close it
after the database closes or an open fails, and do not subscribe to post-hoc
resource-change listeners for invalidation. On a replace callback they retire
the old database and the next query opens the new file silently without
prompting the user. Audio timing data is loaded fully into memory and audio
files are read by the platform player, so the audio repository has no long-lived
resource-file handle to register.

# Implementation Notes

- `ResourceHandle` and `ResourceHandleCallback` live in
  `lib/resources/resource_service.dart`.
- `BibleRepository` and `GlossRepository` compose
  `lib/domains/resources/database_registry.dart`, which requests a handle
  before opening a database and closes it on retire or failed open. Gloss
  handles are keyed by language code; the old `GlossService` is removed.
- `DownloadService.downloadZip` accepts an optional replacement hook that wraps
  the destination swap.
- Post-hoc resource-change listeners remain for UI and service state
  notifications, not for file-handle safety.

# Alternatives

- **Keep post-hoc listeners and hope handles close before OS deletion.** The
  listener runs after the delete/replace already happened, so it cannot protect
  an open handle.
- **Make notification advisory and delete immediately.** Deletion would still
  race open handles and could fail or corrupt an in-flight query.
- **Force-delete after a timeout.** Preserves availability at the cost of the
  exact unsafe deletion this mechanism exists to prevent.
- **Add separate delete/replace callback APIs.** One `onChange` callback covers
  both mutations without duplicating registration bookkeeping.
- **Return only a file path from long-lived acquisition.** The path does not
  carry a close operation or change subscription, so callers would have to
  manage identity and teardown separately.

# References

- [Data Repositories](2026-12-25-data-repositories.md)
- [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md)
- `lib/resources/resource_service.dart`
- `lib/resources/download_service.dart`
- `lib/data/bible_repository.dart`
