import sharp from 'sharp';
import path from 'node:path';
import fs from 'node:fs/promises';
import type { Box2d } from './types.js';

interface CropResult {
  itemName: string;
  outputPath: string;
  width: number;
  height: number;
}

export async function cropBoundingBoxes(
  imagePath: string,
  items: { name: string; box_2d: Box2d }[],
  outputDir: string,
  paddingPercent: number = 0.10,
): Promise<CropResult[]> {
  await fs.mkdir(outputDir, { recursive: true });

  // Load and auto-rotate based on EXIF
  const image = sharp(imagePath).rotate();
  const metadata = await image.metadata();

  const imgWidth = metadata.width;
  const imgHeight = metadata.height;

  if (!imgWidth || !imgHeight) {
    throw new Error(`Could not determine image dimensions for ${imagePath}`);
  }

  const results: CropResult[] = [];

  for (let i = 0; i < items.length; i++) {
    const item = items[i];
    const [yMin, xMin, yMax, xMax] = item.box_2d;

    // Convert 0-1000 coordinates to pixels
    const rawLeft = Math.round(xMin * imgWidth / 1000);
    const rawTop = Math.round(yMin * imgHeight / 1000);
    const rawRight = Math.round(xMax * imgWidth / 1000);
    const rawBottom = Math.round(yMax * imgHeight / 1000);
    const rawWidth = rawRight - rawLeft;
    const rawHeight = rawBottom - rawTop;

    // Apply padding
    const padX = Math.round(rawWidth * paddingPercent);
    const padY = Math.round(rawHeight * paddingPercent);

    // Clamp to image bounds
    let left = Math.max(0, Math.min(rawLeft - padX, imgWidth - 1));
    let top = Math.max(0, Math.min(rawTop - padY, imgHeight - 1));
    let width = Math.max(1, Math.min(rawWidth + padX * 2, imgWidth - left));
    let height = Math.max(1, Math.min(rawHeight + padY * 2, imgHeight - top));

    // Skip tiny crops (likely noise)
    if (width < 10 || height < 10) {
      console.warn(`  ⚠ Skipping tiny crop for "${item.name}" (${width}x${height}px)`);
      continue;
    }

    const safeName = item.name
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '');
    const filename = `${String(i + 1).padStart(2, '0')}-${safeName}.jpg`;
    const outputPath = path.join(outputDir, filename);

    await sharp(imagePath)
      .rotate()
      .extract({ left, top, width, height })
      .resize(400, 400, { fit: 'inside', withoutEnlargement: true })
      .jpeg({ quality: 85 })
      .toFile(outputPath);

    results.push({
      itemName: item.name,
      outputPath,
      width,
      height,
    });
  }

  return results;
}
