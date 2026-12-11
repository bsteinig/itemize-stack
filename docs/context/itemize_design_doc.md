# Inventory Management App – v2 Design Document

> **Historical note:** This early design document captures the conceptual 3-node model (Item, Category, Location) and core product workflows. The current implementation uses Fastify, Mercurius GraphQL, Drizzle ORM, and PostgreSQL 16 (rather than the early SQLite/Prisma/tRPC notes below); see [Feature behavior](../features.md) and [Production deployment](../deployment.md) for current behavior and architecture.

## Overview

A personal inventory management web application to help users organize, categorize, and track their belongings. Inspired by Notion in structure and navigability, the app uses three core node types: **Item**, **Category**, and **Location**.

Categories define metadata schemas. Items store the actual data and can be nested. Locations provide context for where an Item is stored.

RFID, QR, or NFC tags are optionally supported to connect physical items to their digital records.

---

## Core Use Case

Help users keep track of what they own, where it is, and its history.
Example: Scan a storage tote and instantly see all contents, including small parts, without opening it.

---

## Object Model

### Primary Entities

* **Item** – Represents a single owned object.
* **Category** – Defines the metadata schema applied to Items. Categories are global.
* **Location** – Physical place assigned to Items for storage context.

### Shared Features

* All objects have:
  `id`, `user_id`, `created_at`, `updated_at`, `deleted` (boolean), `deleted_at` (datetime)
* Relationships:

  * Items belong to one Category.
  * Items may have a Location.
  * Items may have a parent Item (for nesting, max depth: 5 levels).
  * All entities belong to a single workspace.

---

## Metadata System

* Categories define metadata fields for their Items.
* Field values are stored per-Item.
* Supported types:

  * Text
  * Number
  * Date
  * Boolean
  * Select
  * Multiselect
  * Status
  * Person
  * Files
  * Media
  * URL
  * Created at
  * Created by
  * Updated at
  * Updated by
  * ID
  * Color

---

## Tagging System

* Global pool of user-defined tags.
* Any object can have 0..n tags.
* Tags appear as pill-style badges.
* Tags are searchable and filterable.

---

## Check-In/Out & History

### Linking Physical Identifiers

* Items and Locations can have a short, workspace-unique scan code, generated on
  first use. Printable QR labels encode `<origin>/t/<code>`; future RFID or NFC
  tags can carry the same URL.
* Scanning opens a scan view for the place (a Location, or a container Item)
  rather than the full object page. It lists what is recorded there and offers
  one-tap actions: confirm everything is still here, mark an item as not
  there, or move another item here.
* Scanning while signed out returns to the scan view after sign-in.

### Location Freshness

Inventories drift as things move without being recorded. Itemize cannot track
objects live, so it records how recently each Item's placement was confirmed and
makes reconfirming cheap.

* Each Item stores `lastVerifiedAt`/`lastVerifiedBy`, a `locationStatus`
  (`present` or `missing`), and `missingSince`.
* Creating an Item, moving it (Location or parent), confirming it ("Still
  here"), or accepting it in a photo check updates `lastVerifiedAt` and clears
  `missing`. "Not there" marks it `missing` without changing its recorded place.
* The UI presents a freshness state: **Recently confirmed** (under 30 days),
  **Not confirmed lately** (under 180 days), **Location unconfirmed**, or
  **Missing**. Freshness is advisory; it never moves or hides Items.
* Missing Items appear on the dashboard and can be filtered in the Items list.

### Check with Photo

A photo check reconciles one Location or container Item against a single
photograph, reusing the image ingestion pipeline.

* Detected objects are matched against Items recorded in that place and
  elsewhere in the workspace. The review groups results as *Confirmed here*,
  *Moved here* (recorded elsewhere), *Not in your inventory here* (new, or a
  possible match to choose), and *Not seen* (recorded here but not detected).
* Nothing changes until the user accepts a row. Accepting confirms, relocates,
  or creates the Item; accepting a *Not seen* row marks it missing. *Accept all*
  never marks Items missing, and ambiguous matches must be resolved first.
* Entry points: the Location and Item "More actions" menus, the contents cards
  on those pages, and the scan view.

### Check-In/Check-Out

* Manual or semi-automated.
* Tracks `location`, `timestamp`, and optional `note`.
* Cascades to child Items if enabled.

### History Timeline

* Each Item has a log of:

  * Check-in/out events
  * Metadata edits
  * Moves (parent/child changes)
  * Location changes
  * Location confirmations and missing reports

(Category schema changes are not tracked in history.)

---

## Search & Navigation

### Spotlight Search (Cmd/Ctrl + K)

* Global fuzzy search.
* Searches name, tags, and metadata values.

### Full Search Page

* Faceted filtering:

  * Category
  * Location
  * Metadata fields
  * Tags
  * Dates

---

## Object Page Layout

### Header (NodeHeader)

* Asset (Icon, Color, Emoji)
* Name
* Description
* Favorite toggle
* Parent (Item parent if one exists)
* Created At/By, Updated At/By

### Global Layout Header

* Breadcrumbs based on Item nesting.

  * Example: `3D Printer > Hotend`
* Category and Location displayed as pills (not in breadcrumb).

### Body Cards by Node Type

**Category Page**

* Metadata schema editor.
* List of all Items in the Category with search, filter, sort.

**Item Page**

* Metadata values (from Category schema).
* Notes/media preview.
* Child Items list.
* History timeline.

**Location Page**

* List of all Items in the Location.
* Search, filter, sort.
* Check-in/out actions.

---

## Auth & Users

* **MVP**: Email + password sign-in using `better-auth`.
* All records scoped by `user_id` for future multi-user support.

---

## Database & Backend

### Database

* ORM: Prisma
* DB: SQLite (MVP), Postgres-compatible for scaling

### Backend

* Node.js + tRPC + TypeScript
* End-to-end type safety with Prisma models
* CRUD + search + soft delete per node type

---

## Frontend

* Framework: Vite + React
* Routing: TanStack Router (hand-rolled)
* Data: TanStack Query
* Global State: Zustand
* Inline editing for all fields
* Breadcrumb + NodeHeader navigation

---

## Deletion Strategy

* Soft deletion: `deleted = true`, `deleted_at = now()`
* Deleted objects hidden from default queries
* 30-day cleanup task runs on backend

---

## Storage & Hosting

* Local SQLite for database (MVP)
* Local disk storage for media (future: S3 or R2)
* Self-hosted stack (Docker or local scripts)

---

## v1.0 MVP Feature List

* Create/edit/delete Items, Categories, Locations
* Inline metadata editing
* Item nesting (parent/child)
* Tags
* Item media uploads
* Scanning support (manual or scanner UI)
* Check-in/out events
* History log per Item
* Spotlight + full search
* Soft deletion with 30-day trash
* Single user (auth with email/password)

---

## Future Features (Post-1.0)

* Multi-user auth with roles and permissions
* Bulk actions (multi-select, batch move/edit)
* Offline mode (service worker + local cache)
* Notifications/reminders
* Import/export or CSV backup
* Related item graph (M\:N relationships)
* Visual location mapping (floor plan or spatial tracking)

---

This v2 design doc replaces the outdated v1 and reflects the current 3-node model, updated tech stack, and UI structure.

---