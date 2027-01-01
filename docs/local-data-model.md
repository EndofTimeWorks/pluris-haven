# Local data model

The mobile app owns the main copy of a person's data. Local features do not
depend on an account, network connection, or Pluris Haven server.

The current Drift database uses schema version 28. Its tables cover:

- the system profile, members, groups, tags, and privacy buckets;
- custom fields, custom-field type-migration provenance, and named fronts;
- front sessions, their members, and front audit events;
- notes, journals, revisions, messages, channels, and categories;
- polls, options, votes, and vote events;
- reminders, notifications, pending actions, and preferences; and
- import records and optional retained source payloads.

The table definitions and migrations in
`mobile/lib/data/local/app_database.dart` are authoritative. This document is a
summary, not a second schema definition.

Member deletion is a recoverable tombstone flow. A later explicit purge clears
profile payload and member-owned links while retaining only the identifier
needed by historical references; a stale archive update cannot repopulate a
purged member or message tombstone. Custom-field migration provenance is
removed with the member-owned value it records, so it is not retained or
exported after purge. Local tests cover this invariant; device, sync, and
multi-replica deletion evidence remains future work.

Archiving a member hides them from ordinary pickers but does not end their
front or erase their votes. Removing a member ends only their own active front
and keeps their profile recoverable. A permanent purge erases the profile name
and private fields but retains vote and front-history references to the member
ID without the profile, so historical poll totals do not change. A separate
decision is needed before offering deletion of historical votes.

## Encryption boundary

Private text and stored avatar references are encrypted with a key held by the
device. Relationship columns, timestamps, row counts, status flags, and other
metadata needed for local queries remain visible in the SQLite file.

Recent supported pre-alpha upgrades migrate generic protected `ph1:` text to
context-bound `ph2:` ciphertext before later readers/migrations run. This is a
bounded practical upgrade path, not a promise to support every experimental
historic database forever.

The device key is not a portable recovery secret. A password-protected recovery
archive is needed when moving data to a new device without the original key
material.

## Local archive

`buildLocalArchiveJson()` exports a versioned `pluris_haven.local_archive`
document. It includes the system profile, content records, relationships,
preferences, import history, and portable avatar assets that belong to the
local system.
The current writer uses inner JSON version 3 to retain subsystem groups. This
reader accepts versions 1, 2 and 3; missing subsystem flags in older archives
restore as false, and the preview warns when those archives contain groups.
Older readers reject version 3 before importing any records.
Restore refuses an unknown inner version,
a non-empty collection it does not recognise, or a non-empty unknown field in a
native archive record. Empty optional fields and collections remain accepted.
Native restores also stop if a broken link would otherwise be discarded.
External file imports use a separate normaliser and can retain unsupported source
data in raw payloads where that format permits. A future format needs its own
version change or equivalent pre-import protection.

Plain JSON exposes the exported content and must be treated as private. The
password-protected archive wraps that JSON for portable recovery. A restore
rehearsal can test an archive in a clean temporary database without changing the
live one.

The archive writer in `mobile/lib/data/local/archive_store.dart` is the
authoritative list of exported collections.

## Optional server

The server currently provides optional accounts, revocable sessions, one-time
password recovery, encrypted backup storage, friend requests, and blocking.
The mobile app encrypts backup chunks before upload, so the server does not
receive archive plaintext or the device master key.

The current mobile client can list/download eligible encrypted server snapshots
and merge a restorable snapshot back into local data when it still has the
required key and restore metadata. Server snapshots are therefore a device-key
backup path, not portable recovery.

General bidirectional content sync, sharing grants, remote messaging and
federation are not implemented. None of them is required for local use. The
long-term sync model is transport-independent rather than inherently tied to the
official server.

## Optional local API

The native local API implementation is separate from the optional hosted server.
It is currently hidden pending Experimental feature controls; startup retires
legacy enable choices rather than starting a listener. Its client grants are
encrypted local preferences; raw client tokens are never stored. See
[`local-api.md`](local-api.md) for the v1 contract and scope model.
