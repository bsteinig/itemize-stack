# Image Ingestion POC

Throwaway CLI script to validate whether a vision LLM can reliably extract structured inventory data from photos of items. This is a pre-implementation spike for the full image ingestion pipeline.

## Setup

```bash
cd scripts/image-poc
pnpm install
```

Set your API key:
```bash
export GOOGLE_API_KEY="your-gemini-api-key"
# or
export OPENAI_API_KEY="your-openai-api-key"
```

## Usage

```bash
# Basic: analyze a photo with Gemini (two-pass, default)
pnpm start photo.jpg

# Use OpenAI GPT-4o instead
pnpm start photo.jpg --provider openai

# Single-pass mode (compare with two-pass)
pnpm start photo.jpg --single-pass

# Verbose output + skip cropping
pnpm start photo.jpg --verbose --no-crop

# Full options
pnpm start photo.jpg --provider gemini --verbose
```

## What It Does

1. **Pass 1 (Identification)**: Sends the photo + category list to the LLM. Returns: item names, descriptions, categories, bounding boxes, confidence scores.
2. **Pass 2 (Metadata)**: For each identified item, sends the photo + that item's category metadata schema. Returns: metadata field values, location inference, parent-child relationships.
3. **Cropping**: Uses bounding boxes to crop individual item thumbnails from the original photo.
4. **Output**: Prints structured results to stdout. Saves JSON + crops to `output/<timestamp>/`.

## What We're Validating

- Does the LLM identify multiple items in group photos?
- Does category matching work with IDs?
- Is metadata extraction useful for visual fields?
- Are bounding boxes accurate enough for cropping?
- What's the latency and cost per image?
- Is two-pass better than single-pass?

## Fixtures

Hardcoded workspace context (no database needed):
- 9 categories with metadata schemas (Electronics, Tools, Books, Kitchen, Clothing, Sports, Storage, Office, Hobbies)
- 6 locations (Garage, Kitchen, Office, Bedroom Closet, Living Room, Basement)

## Output

Results are saved to `output/<timestamp>/`:
- `results.json` — full structured extraction output
- `01-item-name.jpg` — cropped thumbnail per identified item
