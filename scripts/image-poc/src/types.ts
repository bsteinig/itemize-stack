// Shared types for the image ingestion POC

export interface CategoryFixture {
  id: string;
  name: string;
  description: string;
  metadataSchema: MetadataField[];
}

export interface MetadataField {
  key: string;
  label: string;
  type: 'text' | 'number' | 'select' | 'boolean';
  options?: string[];
  visuallyExtractable: boolean;
}

export interface LocationFixture {
  id: string;
  name: string;
  description: string;
}

export interface ExistingEntity {
  existingId: string;
}

export interface SuggestedEntity {
  suggested: string;
}

export type EntityReference = ExistingEntity | SuggestedEntity;

/** Bounding box in Gemini's native format: [y_min, x_min, y_max, x_max] normalized 0-1000 */
export type Box2d = [number, number, number, number];

export interface BoundingBox {
  x: number; // normalized 0-1, top-left x (derived from Box2d)
  y: number; // normalized 0-1, top-left y (derived from Box2d)
  width: number; // normalized 0-1
  height: number; // normalized 0-1
}

/** Convert Gemini's native box_2d [y_min, x_min, y_max, x_max] 0-1000 to {x, y, width, height} 0-1 */
export function convertBox2d(box: Box2d): BoundingBox {
  const [yMin, xMin, yMax, xMax] = box;
  return {
    x: xMin / 1000,
    y: yMin / 1000,
    width: (xMax - xMin) / 1000,
    height: (yMax - yMin) / 1000,
  };
}

export interface IdentifiedItem {
  name: string;
  description: string;
  category: EntityReference;
  box_2d: Box2d;
  boundingBox: BoundingBox; // derived from box_2d for downstream consumers
  confidence: number;
  isContainer: boolean;
}

export interface ExtractedMetadata {
  itemName: string;
  metadata: Record<string, string | number | boolean | null>;
  location: EntityReference | null;
  parentItemName: string | null;
  confidence: Record<string, number>;
}

export interface Pass1Result {
  items: IdentifiedItem[];
  tokenUsage: TokenUsage;
  durationMs: number;
}

export interface Pass2Result {
  items: ExtractedMetadata[];
  tokenUsage: TokenUsage;
  durationMs: number;
}

export interface TokenUsage {
  promptTokens: number;
  completionTokens: number;
  totalTokens: number;
}

export interface ExtractionResult {
  imagePath: string;
  pass1: Pass1Result;
  pass2: Pass2Result;
  totalDurationMs: number;
  estimatedCost: number;
  provider: string;
  model: string;
  mode: 'two-pass' | 'single-pass';
}
