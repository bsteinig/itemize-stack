import { generateText, Output } from 'ai';
import { createGoogleGenerativeAI } from '@ai-sdk/google';
import { createOpenAI } from '@ai-sdk/openai';
import fs from 'node:fs/promises';
import path from 'node:path';

import {
  pass1OutputSchema,
  pass2OutputSchema,
  singlePassOutputSchema,
} from './schemas.js';
import { categories, locations, getVisualFields, getCategoryById } from './fixtures.js';
import type {
  CategoryFixture,
  Pass1Result,
  Pass2Result,
  TokenUsage,
  IdentifiedItem,
  ExtractedMetadata,
  ExtractionResult,
  Box2d,
} from './types.js';
import { convertBox2d } from './types.js';

// --- Provider setup ---

type ProviderName = 'gemini' | 'openai';

const MODELS: Record<ProviderName, string> = {
  gemini: 'gemini-2.5-flash',
  openai: 'gpt-4o',
};

// Approximate costs per 1M tokens (input/output)
const COST_PER_1M: Record<ProviderName, { input: number; output: number }> = {
  gemini: { input: 0.15, output: 0.60 },
  openai: { input: 2.50, output: 10.0 },
};

function getModel(provider: ProviderName) {
  if (provider === 'gemini') {
    const google = createGoogleGenerativeAI({ apiKey: process.env.GOOGLE_API_KEY });
    return google(MODELS.gemini);
  }
  const openai = createOpenAI({ apiKey: process.env.OPENAI_API_KEY });
  return openai(MODELS.openai);
}

function estimateCost(provider: ProviderName, usage: TokenUsage): number {
  const rates = COST_PER_1M[provider];
  return (
    (usage.promptTokens / 1_000_000) * rates.input +
    (usage.completionTokens / 1_000_000) * rates.output
  );
}

function extractTokenUsage(usage: Record<string, unknown> | undefined): TokenUsage {
  return {
    promptTokens: (usage?.promptTokens as number) ?? 0,
    completionTokens: (usage?.completionTokens as number) ?? 0,
    totalTokens: (usage?.totalTokens as number) ?? 0,
  };
}

// --- Image loading ---

async function loadImageAsDataUrl(imagePath: string): Promise<string> {
  const buffer = await fs.readFile(imagePath);
  const ext = path.extname(imagePath).toLowerCase();
  const mimeTypes: Record<string, string> = {
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.png': 'image/png',
    '.webp': 'image/webp',
    '.heic': 'image/heic',
  };
  const mime = mimeTypes[ext] ?? 'image/jpeg';
  return `data:${mime};base64,${buffer.toString('base64')}`;
}

// --- Prompt builders ---

function buildCategoryContext(): string {
  return categories
    .map((c) => `- ID: "${c.id}" | Name: "${c.name}" | Description: ${c.description}`)
    .join('\n');
}

function buildLocationContext(): string {
  return locations
    .map((l) => `- ID: "${l.id}" | Name: "${l.name}" | Description: ${l.description}`)
    .join('\n');
}

function buildMetadataContext(category: CategoryFixture): string {
  const fields = getVisualFields(category);
  if (fields.length === 0) return 'No metadata fields to extract for this category.';
  return fields
    .map((f) => {
      let desc = `- "${f.key}" (${f.label}): type=${f.type}`;
      if (f.options) desc += `, options=[${f.options.join(', ')}]`;
      return desc;
    })
    .join('\n');
}

const PASS1_SYSTEM = `You are an inventory extraction assistant. You analyze photos of physical objects and identify each distinct ITEM visible in the image. Items are discrete, portable objects that a person would own and want to track in a personal inventory.

Rules:
- Identify every distinct portable item visible in the image
- DO NOT identify furniture, shelving, drawers, cabinets, walls, floors, or built-in fixtures — these are the CONTEXT/LOCATION, not inventory items
- DO NOT identify the container/shelf structure itself — only the objects ON or IN it
- For each item, provide a concise name, brief description, and its bounding box
- Match items to existing categories by returning the category ID. If no existing category fits, suggest a new category name
- Return bounding boxes as box_2d: [y_min, x_min, y_max, x_max] with integer coordinates normalized 0-1000, where (0,0) is the top-left and (1000,1000) is the bottom-right of the image
- Set isContainer=true ONLY for portable containers (boxes, totes, bags) that visibly contain other items — NOT for furniture or shelves
- Be conservative with confidence scores: only score >0.8 if the item is clearly visible and identifiable
- Return null/empty rather than guessing for fields you cannot determine from the image
- Do NOT invent items that are not clearly visible`;

function buildPass1Prompt(): string {
  return `Identify all distinct items in this photo.

Available categories (match by ID when possible):
${buildCategoryContext()}

If an item doesn't match any existing category, use a "suggested" name instead of an ID.`;
}

function buildPass2Prompt(matchedItems: { name: string; category: CategoryFixture }[]): string {
  const itemContexts = matchedItems
    .map((item) => {
      const fields = getVisualFields(item.category);
      const fieldExample = fields
        .map((f) => `"${f.key}": { "value": <${f.type}${f.options ? ` one of: ${f.options.join('|')}` : ''}>, "confidence": <0-1> }`)
        .join(',\n        ');
      return `Item: "${item.name}" (Category: ${item.category.name})
    Expected metadata keys and types:
      {
        ${fieldExample}
      }`;
    })
    .join('\n\n');

  return `For each identified item below, extract metadata fields and infer location/parent relationships.

Available locations (match by ID when possible):
${buildLocationContext()}

Items to extract metadata for:
${itemContexts}

CRITICAL: The "metadata" field for each item MUST contain the keys listed above. For each key, return an object with "value" (the extracted value, or null if not visible) and "confidence" (0.0 to 1.0). Do NOT return an empty metadata object.

Example metadata array for an Electronics item:
[
  { "key": "brand", "value": "Sony", "confidence": 0.9 },
  { "key": "model", "value": null, "confidence": 0.0 },
  { "key": "condition", "value": "Good", "confidence": 0.7 },
  { "key": "color", "value": "Black", "confidence": 0.95 }
]

Rules:
- Populate ALL listed metadata keys for each item
- Use null for value only if truly not determinable from the image
- For location, infer from the visible surroundings in the photo
- For parentItemName, only set if this item is visibly INSIDE another item from the list`;
}

const PASS2_SYSTEM = `You are an inventory metadata extraction assistant. Given previously identified items and their category schemas, you extract detailed metadata from the photo.

IMPORTANT: You MUST attempt to populate metadata fields for each item. For each item, use the exact field keys listed under "Metadata fields to extract" as the keys in the metadata record. For each key, return an object with "value" and "confidence".

Rules:
- For each metadata field key listed, return { "value": <extracted value or null>, "confidence": <0-1> }
- Extract values you can see or confidently infer from the photo (brand logos, colors, materials, form factor, etc.)
- Set value to null ONLY when the field truly cannot be determined from the image
- Confidence: 0.9+ = clearly readable, 0.5-0.8 = inferred from visual cues, <0.5 = uncertain
- Match locations by ID when possible, suggest new if none fit
- Parent-child: only set if the item is visibly contained within another identified item`;

const SINGLE_PASS_SYSTEM = `You are an inventory extraction assistant. You analyze photos of physical objects, identify each discrete portable ITEM, and extract structured metadata. Items are objects a person would own and want to track — NOT furniture, shelving, drawers, walls, or fixtures.

Rules:
- Identify every distinct portable item visible in the image
- DO NOT identify furniture, shelving, drawers, cabinets, or built-in fixtures — these are context, not items
- Match categories and locations by ID when possible; suggest new names when no match fits
- Only fill metadata fields you can actually see — return null for invisible/unknown fields
- Return bounding boxes as box_2d: [y_min, x_min, y_max, x_max] with integer coordinates normalized 0-1000, where (0,0) is the top-left and (1000,1000) is the bottom-right
- isContainer=true ONLY for portable containers (boxes, totes, bags) — NOT for furniture or shelves
- Parent-child: only set if visibly contained within another identified item
- Be conservative: prefer null over fabrication`;

function buildSinglePassPrompt(): string {
  // Only send category names + IDs (not full schemas) to avoid context explosion
  const categoryList = categories
    .map((c) => {
      const fields = getVisualFields(c);
      const fieldNames = fields.map((f) => f.key).join(', ');
      return `- ID: "${c.id}" | "${c.name}" — fields: [${fieldNames}]`;
    })
    .join('\n');

  return `Identify all items in this photo and extract metadata for each.

Categories (match by ID, with their extractable metadata fields):
${categoryList}

Locations (match by ID):
${buildLocationContext()}

For metadata, use the field keys from the matched category. Only fill visually evident values.`;
}

// --- Extraction functions ---

export async function runPass1(
  imagePath: string,
  provider: ProviderName,
  verbose: boolean,
): Promise<Pass1Result> {
  const start = Date.now();
  const model = getModel(provider);
  const imageUrl = await loadImageAsDataUrl(imagePath);

  if (verbose) console.log('  → Running pass 1: item identification...');

  const result = await generateText({
    model,
    system: PASS1_SYSTEM,
    messages: [
      {
        role: 'user',
        content: [
          { type: 'image', image: imageUrl },
          { type: 'text', text: buildPass1Prompt() },
        ],
      },
    ],
    output: Output.object({ schema: pass1OutputSchema }),
  });

  const output = result.experimental_output;
  if (!output) throw new Error('Pass 1 returned no structured output');

  const tokenUsage = extractTokenUsage(result.usage as unknown as Record<string, unknown>);
  const durationMs = Date.now() - start;

  if (verbose) {
    console.log(`  ✓ Pass 1 complete: ${output.items.length} items found (${durationMs}ms)`);
  }

  return {
    items: output.items.map((item) => ({
      name: item.name,
      description: item.description,
      category: item.category as IdentifiedItem['category'],
      box_2d: item.box_2d as Box2d,
      boundingBox: convertBox2d(item.box_2d as Box2d),
      confidence: item.confidence,
      isContainer: item.isContainer,
    })),
    tokenUsage,
    durationMs,
  };
}

export async function runPass2(
  imagePath: string,
  identifiedItems: IdentifiedItem[],
  provider: ProviderName,
  verbose: boolean,
): Promise<Pass2Result> {
  const start = Date.now();
  const model = getModel(provider);
  const imageUrl = await loadImageAsDataUrl(imagePath);

  // Match identified items to categories for metadata schema context
  const matchedItems = identifiedItems.map((item) => {
    let category: CategoryFixture | undefined;
    if ('existingId' in item.category) {
      category = getCategoryById(item.category.existingId);
    }
    // Fallback: use a generic minimal schema for suggested categories
    if (!category) {
      category = {
        id: 'suggested',
        name: 'suggested' in item.category ? item.category.suggested : 'Unknown',
        description: 'Suggested new category',
        metadataSchema: [
          { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
          { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
          { key: 'material', label: 'Material', type: 'text', visuallyExtractable: true },
        ],
      };
    }
    return { name: item.name, category };
  });

  if (verbose) console.log('  → Running pass 2: metadata extraction...');

  const result = await generateText({
    model,
    system: PASS2_SYSTEM,
    messages: [
      {
        role: 'user',
        content: [
          { type: 'image', image: imageUrl },
          { type: 'text', text: buildPass2Prompt(matchedItems) },
        ],
      },
    ],
    output: Output.object({ schema: pass2OutputSchema }),
  });

  const output = result.experimental_output;
  if (!output) throw new Error('Pass 2 returned no structured output');

  const tokenUsage = extractTokenUsage(result.usage as unknown as Record<string, unknown>);
  const durationMs = Date.now() - start;

  if (verbose) {
    console.log(`  ✓ Pass 2 complete: ${output.items.length} items enriched (${durationMs}ms)`);
  }

  const mappedItems: ExtractedMetadata[] = output.items.map((item) => {
    const flatMetadata: Record<string, string | number | boolean | null> = {};
    const flatConfidence: Record<string, number> = {};
    for (const field of item.metadata) {
      flatMetadata[field.key] = field.value;
      flatConfidence[field.key] = field.confidence;
    }
    return {
      itemName: item.itemName,
      metadata: flatMetadata,
      location: item.location as ExtractedMetadata['location'],
      parentItemName: item.parentItemName,
      confidence: flatConfidence,
    };
  });

  return {
    items: mappedItems,
    tokenUsage,
    durationMs,
  };
}

export async function runSinglePass(
  imagePath: string,
  provider: ProviderName,
  verbose: boolean,
): Promise<ExtractionResult> {
  const start = Date.now();
  const model = getModel(provider);
  const imageUrl = await loadImageAsDataUrl(imagePath);

  if (verbose) console.log('  → Running single-pass extraction...');

  const result = await generateText({
    model,
    system: SINGLE_PASS_SYSTEM,
    messages: [
      {
        role: 'user',
        content: [
          { type: 'image', image: imageUrl },
          { type: 'text', text: buildSinglePassPrompt() },
        ],
      },
    ],
    output: Output.object({ schema: singlePassOutputSchema }),
  });

  const output = result.experimental_output;
  if (!output) throw new Error('Single-pass returned no structured output');

  const tokenUsage = extractTokenUsage(result.usage as unknown as Record<string, unknown>);
  const durationMs = Date.now() - start;

  if (verbose) {
    console.log(`  ✓ Single-pass complete: ${output.items.length} items (${durationMs}ms)`);
  }

  // Reshape into pass1/pass2 format for consistent output
  const pass1Items: IdentifiedItem[] = output.items.map((item) => ({
    name: item.name,
    description: item.description,
    category: item.category as IdentifiedItem['category'],
    box_2d: item.box_2d as Box2d,
    boundingBox: convertBox2d(item.box_2d as Box2d),
    confidence: item.confidence,
    isContainer: item.isContainer,
  }));

  const pass2Items: ExtractedMetadata[] = output.items.map((item) => {
    const flatMetadata: Record<string, string | number | boolean | null> = {};
    const flatConfidence: Record<string, number> = {};
    for (const field of item.metadata) {
      flatMetadata[field.key] = field.value;
      flatConfidence[field.key] = field.confidence;
    }
    return {
      itemName: item.name,
      metadata: flatMetadata,
      location: item.location as ExtractedMetadata['location'],
      parentItemName: item.parentItemName,
      confidence: flatConfidence,
    };
  });

  return {
    imagePath,
    pass1: { items: pass1Items, tokenUsage, durationMs },
    pass2: { items: pass2Items, tokenUsage: { promptTokens: 0, completionTokens: 0, totalTokens: 0 }, durationMs: 0 },
    totalDurationMs: durationMs,
    estimatedCost: estimateCost(provider, tokenUsage),
    provider,
    model: MODELS[provider],
    mode: 'single-pass',
  };
}

export async function runTwoPass(
  imagePath: string,
  provider: ProviderName,
  verbose: boolean,
): Promise<ExtractionResult> {
  const totalStart = Date.now();

  const pass1 = await runPass1(imagePath, provider, verbose);
  const pass2 = await runPass2(imagePath, pass1.items, provider, verbose);

  const totalDurationMs = Date.now() - totalStart;
  const totalTokens: TokenUsage = {
    promptTokens: pass1.tokenUsage.promptTokens + pass2.tokenUsage.promptTokens,
    completionTokens: pass1.tokenUsage.completionTokens + pass2.tokenUsage.completionTokens,
    totalTokens: pass1.tokenUsage.totalTokens + pass2.tokenUsage.totalTokens,
  };

  return {
    imagePath,
    pass1,
    pass2,
    totalDurationMs,
    estimatedCost: estimateCost(provider, totalTokens),
    provider,
    model: MODELS[provider],
    mode: 'two-pass',
  };
}
