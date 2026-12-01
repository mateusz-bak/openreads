# BookWyrm sync

Optional two-way sync between Openreads and a [BookWyrm](https://joinbookwyrm.com)
account. Only in the `hbasria/openreads` fork. It needs a BookWyrm instance that
runs the client API from `hbasria/bookwyrm` (branch `client-api`, documented
in `docs/api.md` there); `https://bookwyrm.tr` does.

## Using it

1. Settings → App → **BookWyrm sync**.
2. Check the instance address (default `https://bookwyrm.tr`) and tap **Sign
   in**. The instance's sign-in and consent page opens in the system browser;
   after you allow access you come back to Openreads (`openreads://oauth`).
3. Tap **Sync now**. The first sync asks before it shelves your local books on
   BookWyrm.
4. Optional switches, both off by default:
   - **Automatic sync**: syncs when the app starts, when you come back to it
     (if the last sync is older than 2 minutes) and 15 seconds after you add,
     edit or delete a book. It starts working after the first sync by hand.
     There is no background sync while the app is closed.
   - **Sync reviews**.

**Sign out** revokes the tokens on the server and forgets which local book is
which BookWyrm edition. Books stay on both sides.

Sign-in works on Android and iOS. Linux and Windows would need a localhost
redirect, which is not registered yet.

## What is synced

| Openreads | BookWyrm |
|---|---|
| status: finished / in progress / for later / unfinished | shelf: `read` / `reading` / `to-read` / `stopped-reading` |
| readings (start and finish day) | readthroughs (`start_date`, `finish_date` or `stopped_date`) |
| rating (stored ×10, half stars) | rating 0.5–5, posted with privacy `direct` |
| my review (only with **Sync reviews**) | review content, user's default post privacy |
| book in the trash | book taken off its shelf |

Covers: a book without a local cover gets the BookWyrm cover (downloaded
only from the signed-in instance, checked once per book). Local covers are
never uploaded.

Not synced: tags, notes, favourites, book format, custom reading time.
Shelving never posts a status (`post_status: false`), but BookWyrm still
federates shelf changes to followers as it always does.

## Privacy

- No network request goes to BookWyrm until the user signs in. **Automatic
  sync** is off by default; with it off, only **Sync now** talks to the
  server.
- Tokens live in secure storage only (Keychain on iOS, Keystore-backed
  storage on Android). They are not in shared preferences, backups, logs or
  error messages. `BookwyrmTokens.toString()` leaves them out on purpose.
- The book links are in a separate database, `bookwyrm_sync.db`, next to
  `Books.db`. Backups and the library database are unchanged.
- No analytics.

## How it works

Code: `lib/core/helpers/bookwyrm/` (API client, OAuth, mapping, sync engine),
`lib/logic/cubit/bookwyrm_sync_cubit.dart` (sign-in, settings, running a sync),
`lib/ui/settings_screen/settings_bookwyrm_screen.dart`.

**OAuth.** Authorization code with PKCE (S256), scopes `read write`, public
client. Access tokens last 10 hours and are refreshed with the refresh token
(90 days, rotated on every use) before they expire or after a 401. If the
refresh fails the app signs out and asks the user to sign in again.

**Links.** For every local book the sync keeps the BookWyrm edition id and
the *base*: the synced state both sides agreed on last time.

**A sync run:**

1. Fetch remote books: all shelved books on the first run, afterwards
   `GET /books?updated_since=<last sync − 10 min>` plus `GET /books/ids` to
   notice books unshelved on the server.
2. Linked books: three-way merge of base, local state and remote state, field
   by field (shelf, rating, readings, review). A field changed on one side
   takes that side's value. Changed on both sides: the newer change wins
   (local `dateModified` vs. the newest of BookWyrm's `shelved_date`,
   readthrough `updated` and review `updated`). The server wins a tie.
   Then write what differs to each side.
3. Shelved remote books without a link: matched to a local book by ISBN
   (10 and 13 compare equal), Open Library id, or title + first author's
   surname; otherwise created locally.
4. Local books without a link: looked up with `search?isbn=` (ISBN-13, then
   ISBN-10), then `search?q=title author`; results that are only on a remote
   connector are added with `books/resolve` first. Books that are not found are
   tried again only after their title, author or ISBN changes.

When a book is first linked, readings from both sides are joined instead of
picked.

**Special cases.**

- Moving a book to the trash unshelves it on BookWyrm. Restoring it shelves it
  again.
- Deleting a book permanently unshelves it on BookWyrm and drops the link.
- A book unshelved on BookWyrm is kept locally and *detached*: local edits are
  no longer pushed, until it is shelved on BookWyrm again.
- Clearing a rating locally does not clear it on BookWyrm (the API cannot
  remove ratings), so the server's rating comes back.
- Reading days are sent as noon of that day (`2026-06-02T12:00:00`, read in
  the BookWyrm account's time zone) and read back in the device's time zone,
  so the day stays the same unless the two time zones are 12 hours or more
  apart. Dates entered on the BookWyrm website are midnight, so they can show
  one day earlier on a device west of the account's time zone.
- If any book fails, the last-sync time is not moved, so the next run sees the
  same changes again. Changes seen twice are harmless.

Every edit made through the app now updates the book's `dateModified`
(`BookCubit.updateBook`). Downloading a missing cover does not.

## Tests

```shell
flutter test test/core/helpers/bookwyrm
```

`bookwyrm_mapping_test.dart` covers status, rating and reading mapping,
matching, merging and the OAuth helpers. `bookwyrm_sync_test.dart` runs the
engine against an in-memory BookWyrm (`fake_bookwyrm.dart`).

## Known gaps in the API

- No way to remove a rating (`DELETE /books/{id}/rating`).
- The BookWyrm login page ignores `next` and always redirects to `/`, so a
  user who is not signed in to the website lands on the home page instead of
  the OAuth consent page and has to tap **Sign in** again.
- `GET /me` does not return the account's time zone, so dates entered on the
  website cannot be read exactly on a device in another time zone.
- Book objects have no single `updated` time. Rating changes do not show in
  `shelved_date` or readthrough/review `updated`, so a conflict on the rating
  alone is decided by the other times.
