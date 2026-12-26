# Resource-file Holder Callbacks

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

**File-path acquisition can register a release callback.** `getResourceLocalPath`
takes an optional `ResourceFileHolder` carrying an async release callback.
Holders are matched by object identity, and `unregisterResourceFileHolder`
removes the exact holder when the owning handle closes or is ejected.

**Deletion and replacement block until holders release.** `ResourceService`
serializes file-path acquisition, deletion, and replacement per resource key.
Before deleting or swapping a resource file it awaits every registered
holder's release callback, so holders close before the mutation and new path
acquisition waits until the mutation finishes. Release callbacks close and
unregister their handle rather than acquiring new paths. Holder release errors
are logged and do not prevent other holders from releasing.

**A non-releasing holder aborts the mutation.** Release waits are bounded by a
configurable timeout (10 seconds by default). If any holder has not settled
when the timeout expires, `ResourceInUseException` is thrown and the resource
file and install state are left untouched.

**Replacement fires the same callback as deletion.** `downloadResource` passes
a replacement hook to `DownloadService.downloadZip` that notifies holders and
swaps the destination file inside the same serialized resource operation.
Manifest refresh only updates catalog metadata and never swaps files, so it
does not notify holders.

**Repositories own their holder registration.** `BibleRepository` registers a
holder when opening a handle, awaits handle retirement through its release
callback, and unregisters when the handle closes or an open fails. It no
longer subscribes to post-hoc resource-change listeners for invalidation.
`GlossService` registers for its open gloss database the same way. Audio timing
data is loaded fully into memory and audio files are read by the platform
player, so `AudioService` has no long-lived resource-file handle to register.

# Implementation Notes

- `ResourceFileHolder` and `ResourceFileReleaseCallback` live in
  `lib/resources/resource_service.dart`.
- `lib/data/bible_repository.dart` releases handles before delete/replace
  through its registered holder and unregisters on close or failed open.
- `lib/services/gloss/gloss_service.dart` registers its open gloss database and
  closes it before delete/replace.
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
- **Add separate delete/replace callback APIs.** A single path-acquisition
  registration covers both mutations without duplicating holder bookkeeping.

# References

- [Data Repositories](2026-12-25-data-repositories.md)
- [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md)
- `lib/resources/resource_service.dart`
- `lib/resources/download_service.dart`
- `lib/data/bible_repository.dart`
