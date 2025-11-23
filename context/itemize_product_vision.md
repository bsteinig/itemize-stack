# Introduction
Itemize organizes everything around three node types: Item, Category, and Location.

Categories define the metadata template. They are global — not tied to a single location. Every Item belongs to a Category. The Category sets the metadata fields all its Items share, ensuring consistency for filtering and sorting.

Items represent specific objects. They have a name, description, and metadata values based on their Category. Items can be nested inside other Items for physical containment. Nesting is limited to 5 levels.

Locations represent physical places. An Item can be assigned a Location to show where it’s stored. Locations don’t own Items directly — they are a context field. Locations are used in check-in/out tracking and history.

The structure looks like this:

```pgsql
Category — defines metadata schema  
Location — assigned to Items for context  
Item > Item > … (up to 5 levels)  
```

Navigation is driven by Item nesting. Category and Location are shown as context.

---

# Node Detail Pages
Each node type has its own page. Pages focus on the node’s details, with clear navigation to related content. Deep linking is supported.

## Header
All node pages share the same header layout:

- Asset (Icon, Color, Emoji)

- Name

- Description

- Favorite toggle

- Parent (for Items, this is the parent Item if one exists)

- Basic Metadata (Created At/By, Last Edited At/By)

Categories and Locations have no parent. The consistent header makes switching between node types predictable.

## Global Layout Header
A global header shows breadcrumbs based on Item nesting.
Example:

```mathematica
3D Printer > Hotend
```
Category and Location are displayed as pills in the header, not as part of the breadcrumb.

---

# Body Modules
The page body is built from modular cards, tailored to the node type.

## Category Body
Categories define metadata for all their Items.
Supported field types:

```ts
enum MetadataOption {
  text
  number
  select
  status
  date
  person
  files
  media
  url
  created_at
  created_by
  updated_at
  updated_by
  id
  color
}
```

Category pages also provide an Item list for all Items using that Category, with search, filter, and sort.

## Item Body
The Item page includes:

1. Metadata — Shows all fields defined by the Category with this Item’s values.

2. Content — Preview of any attached notes or media.

3. Child Items — A table of nested Items.

4. History — Timeline of changes, including edits, moves, check-ins/outs, and relationship updates.

## Location Body
The Location page lists all Items assigned to the Location. Search, filter, and sort are available. Check-in/out actions can be triggered from this page.