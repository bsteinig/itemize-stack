# Inventory Management App – v2 Design Document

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

* Items can be linked to an RFID, NFC, or QR tag.
* Scanning opens the Item page or a quick view.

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