import fs from 'node:fs/promises';
import path from 'node:path';
import { runTwoPass, runSinglePass } from './llm.js';
import { cropBoundingBoxes } from './crop.js';
import { getCategoryById } from './fixtures.js';
import type { ExtractionResult } from './types.js';

// --- CLI argument parsing ---

function parseArgs() {
  const args = process.argv.slice(2);
  const flags = {
    provider: 'gemini' as 'gemini' | 'openai',
    singlePass: false,
    verbose: false,
    noCrop: false,
    imagePath: '',
  };

  for (let i = 0; i < args.length; i++) {
    const arg = args[i];
    if (arg === '--provider' && args[i + 1]) {
      const val = args[++i];
      if (val !== 'gemini' && val !== 'openai') {
        console.error(`Unknown provider: ${val}. Use "gemini" or "openai".`);
        process.exit(1);
      }
      flags.provider = val;
    } else if (arg === '--single-pass') {
      flags.singlePass = true;
    } else if (arg === '--verbose' || arg === '-v') {
      flags.verbose = true;
    } else if (arg === '--no-crop') {
      flags.noCrop = true;
    } else if (arg === '--help' || arg === '-h') {
      printHelp();
      process.exit(0);
    } else if (!arg.startsWith('--')) {
      flags.imagePath = arg;
    }
  }

  if (!flags.imagePath) {
    console.error('Error: No image path provided.\n');
    printHelp();
    process.exit(1);
  }

  return flags;
}

function printHelp() {
  console.log(`
Image Ingestion POC — Extract inventory data from photos using vision LLMs

Usage:
  pnpm start <image-path> [options]

Options:
  --provider <gemini|openai>  LLM provider (default: gemini)
  --single-pass               Use single-pass extraction instead of two-pass
  --no-crop                   Skip bounding box cropping
  --verbose, -v               Verbose output
  --help, -h                  Show this help

Environment:
  GOOGLE_API_KEY              Required for Gemini provider
  OPENAI_API_KEY              Required for OpenAI provider

Examples:
  pnpm start photo.jpg
  pnpm start photo.jpg --provider openai --verbose
  pnpm start photo.jpg --single-pass --no-crop
  `);
}

// --- Output formatting ---

function formatEntityRef(ref: { existingId?: string; suggested?: string } | null): string {
  if (!ref) return '—';
  if ('existingId' in ref && ref.existingId) {
    const cat = getCategoryById(ref.existingId);
    return cat ? `${cat.name} (${ref.existingId})` : ref.existingId;
  }
  if ('suggested' in ref && ref.suggested) return `NEW: "${ref.suggested}"`;
  return '—';
}

function printResults(result: ExtractionResult) {
  console.log('\n' + '═'.repeat(70));
  console.log('  EXTRACTION RESULTS');
  console.log('═'.repeat(70));

  console.log(`\n  Image:    ${result.imagePath}`);
  console.log(`  Provider: ${result.provider} (${result.model})`);
  console.log(`  Mode:     ${result.mode}`);
  console.log(`  Duration: ${(result.totalDurationMs / 1000).toFixed(1)}s`);
  console.log(`  Cost:     ~$${result.estimatedCost.toFixed(4)}`);
  console.log(`  Tokens:   ${result.pass1.tokenUsage.totalTokens + result.pass2.tokenUsage.totalTokens} total`);

  if (result.mode === 'two-pass') {
    console.log(`    Pass 1:  ${result.pass1.durationMs}ms (${result.pass1.tokenUsage.totalTokens} tokens)`);
    console.log(`    Pass 2:  ${result.pass2.durationMs}ms (${result.pass2.tokenUsage.totalTokens} tokens)`);
  }

  console.log(`\n  Items found: ${result.pass1.items.length}`);
  console.log('─'.repeat(70));

  for (let i = 0; i < result.pass1.items.length; i++) {
    const item = result.pass1.items[i];
    const meta = result.pass2.items.find((m) => m.itemName === item.name);

    console.log(`\n  [${i + 1}] ${item.name}`);
    console.log(`      Description:  ${item.description}`);
    console.log(`      Category:     ${formatEntityRef(item.category as { existingId?: string; suggested?: string })}`);
    console.log(`      Confidence:   ${(item.confidence * 100).toFixed(0)}%`);
    console.log(`      Container:    ${item.isContainer ? 'Yes' : 'No'}`);
    console.log(
      `      Bounding box: [${item.box_2d.join(', ')}] → (${item.boundingBox.x.toFixed(2)}, ${item.boundingBox.y.toFixed(2)}) ${item.boundingBox.width.toFixed(2)}×${item.boundingBox.height.toFixed(2)}`,
    );

    if (meta) {
      console.log(`      Location:     ${formatEntityRef(meta.location as { existingId?: string; suggested?: string } | null)}`);
      if (meta.parentItemName) {
        console.log(`      Parent:       ${meta.parentItemName}`);
      }

      const metaEntries = Object.entries(meta.metadata).filter(
        ([, v]) => v !== null && v !== undefined,
      );
      if (metaEntries.length > 0) {
        console.log('      Metadata:');
        for (const [key, value] of metaEntries) {
          const conf = meta.confidence[key];
          const confStr = conf !== undefined ? ` (${(conf * 100).toFixed(0)}%)` : '';
          console.log(`        ${key}: ${value}${confStr}`);
        }
      }
    }
  }

  console.log('\n' + '═'.repeat(70));
}

// --- Main ---

async function main() {
  const flags = parseArgs();
  const imagePath = path.resolve(flags.imagePath);

  // Validate image exists
  try {
    await fs.access(imagePath);
  } catch {
    console.error(`Error: Image not found: ${imagePath}`);
    process.exit(1);
  }

  // Validate API key
  if (flags.provider === 'gemini' && !process.env.GOOGLE_API_KEY) {
    console.error('Error: GOOGLE_API_KEY environment variable is required for Gemini provider.');
    process.exit(1);
  }
  if (flags.provider === 'openai' && !process.env.OPENAI_API_KEY) {
    console.error('Error: OPENAI_API_KEY environment variable is required for OpenAI provider.');
    process.exit(1);
  }

  console.log(`\n🔍 Analyzing image: ${path.basename(imagePath)}`);
  console.log(`   Provider: ${flags.provider} | Mode: ${flags.singlePass ? 'single-pass' : 'two-pass'}`);

  let result: ExtractionResult;

  try {
    if (flags.singlePass) {
      result = await runSinglePass(imagePath, flags.provider, flags.verbose);
    } else {
      result = await runTwoPass(imagePath, flags.provider, flags.verbose);
    }
  } catch (err) {
    console.error('\n❌ Extraction failed:', err instanceof Error ? err.message : err);
    if (flags.verbose && err instanceof Error) {
      console.error(err.stack);
    }
    process.exit(1);
  }

  // Print results
  printResults(result);

  // Crop bounding boxes
  if (!flags.noCrop && result.pass1.items.length > 0) {
    const outputDir = path.join(import.meta.dirname, '..', 'output');
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
    const cropDir = path.join(outputDir, timestamp);

    console.log(`\n📐 Cropping ${result.pass1.items.length} bounding boxes...`);
    try {
      const crops = await cropBoundingBoxes(
        imagePath,
        result.pass1.items.map((item) => ({
          name: item.name,
          box_2d: item.box_2d,
        })),
        cropDir,
      );
      console.log(`   ✓ ${crops.length} thumbnails saved to ${cropDir}`);
      for (const crop of crops) {
        console.log(`     • ${crop.itemName} → ${path.basename(crop.outputPath)} (${crop.width}×${crop.height}px)`);
      }
    } catch (err) {
      console.error('   ⚠ Cropping failed:', err instanceof Error ? err.message : err);
    }

    // Save JSON results
    const jsonPath = path.join(cropDir, 'results.json');
    await fs.writeFile(jsonPath, JSON.stringify(result, null, 2));
    console.log(`   📄 Full results saved to ${jsonPath}`);
  }

  console.log('\n✅ Done.\n');
}

main().catch((err) => {
  console.error('Fatal error:', err);
  process.exit(1);
});
