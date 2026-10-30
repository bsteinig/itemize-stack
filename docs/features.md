# Feature behavior

This document records user-visible behavior that spans the API and the client
and is easy to break during refactoring. Operator configuration for these
features lives in [docs/deployment.md](deployment.md). Product intent lives in
[docs/context/](context/). When code and this document disagree, verify the
implementation and update whichever is wrong.

## Authentication

The web client uses Better Auth's HttpOnly session cookies. Native clients use
signed bearer tokens against the same server-side sessions; existing browser
sessions and cookie CSRF protections are unchanged.

Google and GitHub sign-up import the provider's profile photo. The web client
uses that photo for user avatars, falling back to initials when it is unavailable.
The production image policy permits the providers' avatar hosts
(`lh3.googleusercontent.com` and `avatars.githubusercontent.com`), not arbitrary
external image hosts.

- `POST /api/auth/sign-up/email` (`name`, `email`, `password`) and
  `POST /api/auth/sign-in/email` (`email`, `password`) return the signed token in
  the `set-auth-token` response header. Use that header, not the unsigned `token`
  in the JSON body: unsigned bearer tokens are rejected. Depending on the host's
  sign-up policy, account creation can be refused with HTTP 403 and code
  `signup_disabled` ([docs/deployment.md](deployment.md#who-can-create-an-account)).
- Native clients store the token in the Keychain, scoped to the server origin,
  and send `Authorization: Bearer <token>` on auth, GraphQL, image, photo upload,
  workspace transfer, reminder, and push requests. Send no cookies and do not
  forward credentials to other origins. No fabricated `Origin` header is needed.
- `GET /api/auth/get-session` returns `{ session, user }` or `null`. Active
  sessions slide using Better Auth's existing expiry policy without changing
  the token; there is no separate JWT or refresh-token flow.
- `POST /api/auth/sign-out` with the bearer header and `{}` revokes that session,
  including cookie access to the same session. Native clients also clear their
  local credentials and user-scoped caches even if the request fails.
- Protected REST endpoints return HTTP 401 for missing, expired, revoked, or
  invalid sessions. Protected GraphQL fields return `UNAUTHENTICATED` errors
  (normally HTTP 200). Clients must also treat a `null` get-session result as
  signed out. Bearer auth does not bypass workspace membership or role checks.

No database migration or new configuration is required. Deploy the updated
backend to enable bearer auth; older backends do not emit `set-auth-token`.
Preserve `BETTER_AUTH_SECRET` so existing signed sessions remain valid.
Cloudflare Access credentials, where required, are separate from Itemize auth.

Verification: `pnpm --dir itemize-graphql test:postgres -t 'Bearer authentication|PostgreSQL Better Auth cookie lifecycle'`
uses a throwaway PostgreSQL container and exercises both transports. Photo
extraction uses a mocked provider, and media is stored in memory; no real
inventory, uploads, or provider credentials are used.

## Onboarding tour and demo workspace

After an authenticated user has a workspace, their first Dashboard visit offers
an optional six-step tour. It covers locations and categories, manual and photo
item creation, nested containers, Needs attention tags, QR labels and checkout,
and search and the command menu. The tour visits the relevant pages and
highlights their real controls. Using a highlighted control pauses the tour
while the user explores; **Continue tour** returns to that step. Missing items
or unavailable creation controls receive explanations rather than fabricated
examples. The tour supports keyboard navigation, Escape to skip, mobile layouts,
both themes, and reduced motion.

Finishing, skipping, or closing the welcome records a per-user
`onboardingCompletedAt` preference on the server. It survives reloads, sign-ins,
and workspace changes and is not visible to other users. Failed saves show a
retry action. **Replay onboarding tour** in the account menu works at any time
without clearing that preference. Rendering, route changes, interrupted requests,
and component cleanup do not mark the tour complete.

The welcome and empty Dashboard offer **Create Demo Workspace**. This creates
or reopens one active, private demo per user, with that user as its initial admin.
The sample inventory includes two locations, three categories, five items,
toolbox containment, a category property, and attention/high-value tags.
Creation is transactional; concurrent clicks and retries return the same demo.
Reopening preserves edits instead of reseeding. It never writes to the original
workspace, changes the saved default workspace, or completes the tour.
Sample creation makes no AI calls and requires no provider credentials.

Demo workspaces are marked with `isDemo` and remain ordinary editable workspaces.
The demo Dashboard links to the normal workspace management page; removal uses
the existing confirmed workspace deletion flow. After deletion, the user can
create a fresh demo. Reopening does not restore revoked membership.

The tour uses MIT-licensed Driver.js. Text search covers names and descriptions,
not condition/tag filters. Those filters remain on Items. Photo ingestion
depends on the host's configuration and available usage.

## Container locations

Assigning a parent item inherits that parent's location, including **No location**
or a location in the trash. Contained items cannot override their location: remove
or change the parent first. Removing a parent retains the item's current location
unless a new location is provided in the same move.

Moving a container updates the recorded location of all its live contents,
including nested containers. Item edits, bulk writes, scan moves, restores, and
photo-review moves follow the same rule. Each moved item's history shows a
**Moved** entry by the person who moved the container; it is not merged into that
person's ongoing edit of the item. These moves do not confirm that contents were
seen or clear missing reports. Items in the trash are not moved, and neither are
their contents; restoring an item rejoins its container's location and brings its
own contents along.

Upgrading applies migration `0019_contained_item_locations`, which aligns existing
contents with their outermost container without adding history or changing edit
timestamps. Workspace imports apply the same alignment.

Quick Create offers an optional parent picker and previews its inherited location.
Item details and Quick Edit display the inherited location as read-only while a
parent is assigned.

## Quick Create

Members and admins can use **Add Category** on Categories or **Add Location**
on Locations, including when the list is empty or filtered to no matches.
Each button opens the existing Quick Create menu directly at the name field.
Enter a name and choose **Create** to open the new entity's detail page;
new categories also prompt for property suggestions.

The command menu remains available through the sidebar **Create** button and
Cmd/Ctrl+K. **Cancel** in the name step returns to entity selection; Escape
closes the menu. Reopening starts with a fresh name. While creation is in
progress, further submissions and dismissal are blocked. If creation fails,
the menu reports the error and keeps the name available for retry.

## Bulk add inventory

Adding an item to the bulk-add draft resets the item form, including its required
location. The location selector returns to **Select a location**; select a
location for each new item. The same existing or newly drafted location can be
selected again without switching to another option first. **Add Item** is enabled
only when both a name and a location are set.

Enter in the metadata-field or select-option builder adds that field or option,
not its enclosing category. Enter in an ordinary entity field still adds the
entity to the draft.

**Save All** creates categories and their property definitions/options first,
then locations, then items and their property values. These writes are not a
transaction. A creation failure stops remaining creations; a property-value
failure is reported while later property writes continue. Already saved changes
are not rolled back or automatically retried.

If any write fails, a summary shows the saved entity counts and individual
property failures. The draft remains visible, and saving again is blocked until
the user acknowledges the result. **Finish** clears the draft and returns to the
dashboard. A fully successful save retains the usual success message and
dashboard navigation.

## Photo ingestion details

Photo uploads accept workspace and capture-context fields before or after the
image in the multipart request; the web client sends the context first.

New ingestion photos are processed, not retained in Itemize's persistent
application storage. Originals, full-photo previews, and item crops are not
written to the media volume, and accepting an item does not attach a new image.
Existing inventory photos remain available; this change does not delete old media.
The photo is still sent to the configured AI provider for analysis. Its retention
and processing terms are separate from Itemize's application-storage behavior.

**Transient review.** Each browser tab can hold one active review, including its
original photo, preview, local crops, and edits, in memory only. Normal in-app
navigation preserves it; **Return to photo review** reopens it in that same tab
and workspace. Refreshing, closing the tab, or signing out ends access. Old links
and links opened in another tab or device cannot restore review, including runs
created before this change. There is no reselect-photo recovery: start a new
ingestion instead.

**Done**, **Add another photo**, and confirming replacement by a new ingestion
end the review. Waiting decisions are saved before explicit termination; a save
failure keeps review open for correction. Unfinished proposals are discarded,
but accepted inventory and AI usage accounting remain. The browser warns about
refresh/closure while review is unfinished, subject to browser restrictions.

The API temporarily retains non-image proposal data to support transactional
acceptance. Every review read and mutation requires the authenticated creator,
workspace authorization, and a review key held only in the originating tab's
memory. A URL or workspace membership alone does not grant access. Explicit
termination removes the temporary records. Abandoned reviews expire after 24
hours without authorized review activity and are removed by background cleanup;
access fails at expiry even before cleanup runs. Browser-exit cleanup is best
effort, not a guarantee of immediate server-row deletion. Database backups may
retain proposal metadata under the host's backup retention policy.

Accepting a photo proposal saves the item, category/location changes,
and property values in one transaction. **Accept All** saves the entire batch in
one transaction. If a detail cannot be saved, acceptance fails and the proposal
remains pending; the review shows the error and retains edits for correction.

New categories created from a photo receive definitions for the reviewed details.
Items using the same new category in that photo share those definitions.
Existing categories are not silently expanded: details must match active
properties (ignoring surrounding whitespace and case when the match is unique).
Select labels resolve to category option values; multi-selects save as JSON
arrays. During review, enter multi-select options separated by commas. Invalid
types, missing properties, or unrecognized options must be corrected or cleared
before accepting; the error names the item and detail, including in **Accept
All**.

These rules apply to newly created items, including guided photos and new items
from photo checks. Matching an existing item during a photo check only updates
its placement/verification, not its metadata.

Previously accepted items are not automatically repaired. Original extracted
details remain on proposal records, but older reviewer edits may not have been
retained.

## Checkout and return reminders

Items can be checked out from the phone inventory list, item details, or the
quick-edit drawer. **Checked out** shows your active checkouts or the whole
workspace.

On item detail pages, the item name and description lead. Availability and
checkout controls sit alongside the category, location, and parent links below
the header, wrapping onto their own row when space is limited. Available items
use a secondary, outlined **Check out** action; active checkouts retain their
return controls and due-date information.

Detail-page descriptions collapse to three lines when they exceed that height
at the current viewport width. **Show more** reveals the full description;
**Show less** collapses it again. Inline editing always uses the full text.
On mobile, the category, location, and parent controls stack at full width.

- Checkout applies to the whole item record, not part of its quantity or its
  contents. It does not change location, containment, or missing/found status.
- Owners and workspace admins can check out. The checkout user and admins can
  return or change the expected return time. Viewers cannot change custody.
- Return dates are optional. Dates entered on a phone use its local time zone
  and are stored as UTC instants.
- Reminders require an explicit selection and a return time, and default off
  server-wide (see [push configuration](deployment.md#return-reminders-and-web-push)).
- **Inbox** shows saved return reminders separately from recent session activity.
  Device push preferences and subscribed-device management live in
  **Settings → Notifications**. Clearing activity does not clear saved reminders,
  which survive reloads and server restarts. Returning, rescheduling,
  reading a reminder, or losing workspace access prevents pending push delivery
  when the worker next revalidates it.
- Reminder pagination is centered and hidden on an empty or partial first page.
  Later pages retain navigation, including when empty or loading.
- Main navigation is ordered **Dashboard**, **Search**, **Analytics**, **Graph**,
  then **Checked out**. The former `/notifications` page remains accessible for
  existing links.
- Push is best-effort, not an alarm or guaranteed delivery service.
- Workspace exports use format 1.3 to preserve checkout history. Imports assign
  checkout actors to the importing user and never import notification schedules
  or device subscriptions.

Follow-on work, not implemented: daily/weekly inventory digests, offline
mutations, lending to non-users, and automatic checkout of container contents.

Tests:

- Backend (PostgreSQL only; covers locks, concurrency, authorization, persistent
  jobs, retry/cancellation, and transfer):
  `itemize-graphql/tests/integration/postgres/checkouts.test.ts`. Run with
  `pnpm --dir itemize-graphql test:postgres`.
- Frontend: `src/components/items/checkout-control.test.tsx`,
  `src/components/items/mobile-inventory-list.test.tsx`,
  `src/hooks/items/use-checkouts.test.tsx`,
  `src/hooks/shared/use-return-reminders.test.ts`, and
  `src/lib/service-worker.test.ts` in `itemize-web`.

## Installable app (PWA)

Itemize is an **online-first PWA**. Install it from the browser, or on iPhone and
iPad use **Share → Add to Home Screen**.

- Installation does not grant notification permission. iOS/iPadOS Web Push
  requires 16.4 or later and opening the installed Home Screen app before
  enabling notifications.
- HTTPS is required outside localhost; a phone visiting a LAN HTTP address
  cannot use these capabilities.
- Offline navigation shows a reconnect screen. The service worker does not cache
  authenticated pages, inventory, media, or API responses, and offline edits are
  not queued.
- An available update waits for explicit reload confirmation.

## Workspace transfer

Workspace ZIP exports contain inventory, including trash, tags, metadata,
checkout history, and optional item history. The default export reads one
consistent database snapshot before streaming the archive. Existing archive
versions remain importable; import remaps IDs and assigns ownership to the
importing user.

Create-mode import makes a new workspace. Replace-mode import is atomic and
refuses a target containing image records because ZIP exports do not include
media. Concurrent image writes and replacement retain workspace locking; this
is not an image migration tool. Use a matching database/media
[backup](deployment.md#backups-and-restore) for full recovery.

## Add from photo

The **Add from photo** page defaults to open-ended extraction, which may propose
new categories and locations for review.

Item crops use the photo's EXIF-corrected orientation and dimensions, including
portrait phone photos. This applies to open-ended, guided, and check-with-photo
runs.

**Open-ended review.** Accepted items with the same new category or location
name share that category or location within the photo (ignoring case and extra
whitespace). Existing workspace categories and locations are used only when
selected explicitly. This does not merge duplicates created by earlier reviews.
The **New in this photo** panel lists suggested new categories and locations
still used by pending items; renaming one, or choosing an existing one instead,
applies to every pending item using it and is saved for the active review. An item's
own new-name choice still overrides it.

**Guided review** (**Use existing context**). The client sends `mode=guided` plus
an existing `categoryId` and `locationId` in the multipart request, and
optionally an existing `containerItemId`.

- The selected category is each proposal's default. Reviewers may select
  another existing category, but a guided run cannot create a category or
  location or change its fixed location.
- Changing a proposal's category keeps only details compatible with the new
  category. Acceptance waits for the new category's details to load; if loading
  fails, retry from the item card before accepting. Cleared details are omitted.
- The container must belong to the workspace and already be at that location;
  accepting the photo does not move it. The container picker searches and pages
  through items at the selected location rather than loading the whole workspace.
- When a category or location is missing, the guided form links to Add;
  returning from that page requires selecting the photo again.

**Containers in a photo.** A visible portable box or tote is itself an item
proposal unless it is the selected existing container. Review a proposed box
before individually accepting its contents, or use Accept All; rejecting it
leaves the contents as standalone items in the chosen location.

**Quantities.** Interchangeable units of the same thing (cosmetic differences
such as a strap or color aside) are proposed once, with a box per unit and a
quantity; the thumbnail uses the clearest unit and the photo highlights every
unit. Containers are never grouped, and photo checks always list each object
separately. Accepting creates one item with the reviewed quantity. During review,
**Merge with…** folds other pending items into one (they become its units and
use its name and details), and **Split** separates units again: merged items
return as they were, and units the AI grouped become new proposals with their
own locally rendered crop previews. Splitting does not require a stored photo.

**Regenerate.** **Regenerate…** on a pending item asks the model to look at that
item again within its existing box, optionally with a short reviewer note (up to
200 characters, such as "This is a USB-C cable, not Lightning"). It updates the
name, description, category, and details; the box, thumbnail, placement, and
quantity stay, and the item's unsaved edits are replaced. Notes are stripped of
hidden characters and markup and sent as information about the item, not as
instructions. Each item can be regenerated five times; photo checks can't be
regenerated. Token usage is added to the photo's totals.
The client resubmits the browser-held original photo for regeneration; the API
checks its fingerprint and processes it without reading or writing saved media.

**Consistency.** The temporary run context governs the active review. Reloading
ends access rather than restoring a saved review.
Review edits are included in Accept All. Acceptance and rejection lock the
photo's pipeline run in PostgreSQL, so even across API replicas an entire Accept
All batch commits or rolls back together. Termination and expiry cleanup
coordinate with these locks and do not remove accepted inventory.

**Client compatibility.** The web client uses the tab-bound review contract.
Native clients must retain the returned review key and preview in memory, supply
the key on review requests, and resubmit the original for regeneration. Existing
clients cannot recover a review from its ID alone. Native UI parity is outside
V1.0; do not assume an older native build supports this contract.

"Check with photo" compares a location or container with one photo and uses the
same ingestion configuration.

## Suggested category properties

A category page can suggest properties to track (names, types, and choices for
select properties), based on the category's name and, when it has them, its
description, existing properties, and recent item names. Suggestions are only a
draft: choose, rename, retype, or edit choices, then add them together; existing
property names are skipped. A category created with **Quick Create** opens with
suggestions already requested, an empty category shows a prompt, and **Suggest
properties** is available anytime above the property table. Bulk add offers the
same suggestions while defining a new category. Like photo ingestion, this needs
`IMAGE_INGESTION_ENABLED=true` and a `GOOGLE_API_KEY`; otherwise the actions are
hidden.

**Review page.** Identification also returns a short title for the photo (for
example "Box of cables"), stored on the run and used as the review heading and
breadcrumb; runs without one show "Photo review". On wide screens the photo stays
beside the list: the item nearest the middle of the list is highlighted, and
focusing an item or selecting its thumbnail zooms to its box with surrounding
context. On smaller screens the thumbnail opens the same zoomable view.

Items move from **To review** to **Added to inventory** (showing the saved name,
category, and location, with a link to the item) or the collapsed **Dismissed**
list. Accepting or dismissing waits five seconds so it can be undone from the
row or toast. Ordinary in-app navigation keeps review and its waiting decisions
alive; **Add another photo** and **Done** save waiting decisions before ending
review. Refreshing or closing the tab loses unfinished review even when no
decision is inside its undo window.
