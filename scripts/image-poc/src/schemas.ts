import { z } from 'zod';

// --- Entity reference: existing ID or suggested new entity ---

export const entityReferenceSchema = z.union([
  z.object({ existingId: z.string().describe('ID of an existing entity from the provided list') }),
  z.object({ suggested: z.string().describe('Suggested name for a new entity not in the list') }),
]);

// --- Pass 1: Item identification ---

export const boundingBoxSchema = z.array(z.number().int().min(0).max(1000))
  .length(4)
  .describe('Bounding box as [y_min, x_min, y_max, x_max], coordinates normalized 0-1000');

export const identifiedItemSchema = z.object({
  name: z.string().describe('Concise name for the item (e.g., "Red Screwdriver", "MacBook Pro")'),
  description: z.string().describe('Brief description of the item as seen in the photo'),
  category: entityReferenceSchema.describe(
    'Match to an existing category by ID, or suggest a new category name',
  ),
  box_2d: boundingBoxSchema.describe(
    'Bounding box of this item as [y_min, x_min, y_max, x_max], normalized 0-1000',
  ),
  confidence: z
    .number()
    .min(0)
    .max(1)
    .describe('How confident you are about this item identification, 0-1'),
  isContainer: z
    .boolean()
    .describe('True if this item is a container holding other visible items (box, tote, drawer)'),
});

export const pass1OutputSchema = z.object({
  items: z
    .array(identifiedItemSchema)
    .describe('All distinct items identified in the image'),
});

// --- Pass 2: Metadata extraction ---

export const metadataFieldSchema = z.object({
  key: z.string().describe('The metadata field key from the category schema (e.g., "brand", "color")'),
  value: z
    .union([z.string(), z.number(), z.boolean()])
    .nullable()
    .describe('Extracted value, or null if not visible in the image'),
  confidence: z
    .number()
    .min(0)
    .max(1)
    .describe('Confidence in this specific field extraction'),
});

export const extractedItemMetadataSchema = z.object({
  itemName: z.string().describe('Name of the item this metadata belongs to (must match pass 1)'),
  metadata: z
    .array(metadataFieldSchema)
    .describe('Metadata field values extracted from the image. One entry per field key from the category schema.'),
  location: entityReferenceSchema
    .nullable()
    .describe('Inferred location: match existing by ID, suggest new, or null if unknown'),
  parentItemName: z
    .string()
    .nullable()
    .describe(
      'Name of the container item if this item appears inside another item from the list. Null if top-level.',
    ),
});

export const pass2OutputSchema = z.object({
  items: z
    .array(extractedItemMetadataSchema)
    .describe('Metadata extraction for each identified item'),
});

// --- Single-pass combined schema ---

export const singlePassItemSchema = z.object({
  name: z.string().describe('Concise name for the item'),
  description: z.string().describe('Brief description of the item as seen in the photo'),
  category: entityReferenceSchema.describe(
    'Match to an existing category by ID, or suggest a new category name',
  ),
  box_2d: boundingBoxSchema.describe(
    'Bounding box as [y_min, x_min, y_max, x_max], normalized 0-1000',
  ),
  confidence: z.number().min(0).max(1).describe('Overall identification confidence'),
  isContainer: z.boolean().describe('True if this item is a container holding other visible items'),
  metadata: z
    .array(metadataFieldSchema)
    .describe('Metadata fields from the matched category schema'),
  location: entityReferenceSchema
    .nullable()
    .describe('Inferred location or null'),
  parentItemName: z
    .string()
    .nullable()
    .describe('Name of the container item, or null if top-level'),
});

export const singlePassOutputSchema = z.object({
  items: z.array(singlePassItemSchema).describe('All items identified and extracted'),
});
