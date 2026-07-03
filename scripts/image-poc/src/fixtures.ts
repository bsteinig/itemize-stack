import type { CategoryFixture, LocationFixture } from './types.js';

export const categories: CategoryFixture[] = [
  {
    id: 'cat_electronics',
    name: 'Electronics',
    description: 'Electronic devices, gadgets, and accessories',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      { key: 'model', label: 'Model', type: 'text', visuallyExtractable: true },
      {
        key: 'condition',
        label: 'Condition',
        type: 'select',
        options: ['New', 'Like New', 'Good', 'Fair', 'Poor'],
        visuallyExtractable: true,
      },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      { key: 'serial_number', label: 'Serial Number', type: 'text', visuallyExtractable: false },
      { key: 'purchase_date', label: 'Purchase Date', type: 'text', visuallyExtractable: false },
    ],
  },
  {
    id: 'cat_tools',
    name: 'Tools',
    description: 'Hand tools, power tools, and workshop equipment',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      {
        key: 'tool_type',
        label: 'Tool Type',
        type: 'select',
        options: ['Hand Tool', 'Power Tool', 'Measuring', 'Cutting', 'Fastening'],
        visuallyExtractable: true,
      },
      { key: 'material', label: 'Material', type: 'text', visuallyExtractable: true },
      {
        key: 'size',
        label: 'Size',
        type: 'text',
        visuallyExtractable: true,
      },
      { key: 'powered', label: 'Powered', type: 'boolean', visuallyExtractable: true },
    ],
  },
  {
    id: 'cat_books',
    name: 'Books',
    description: 'Books, manuals, and printed media',
    metadataSchema: [
      { key: 'author', label: 'Author', type: 'text', visuallyExtractable: true },
      { key: 'title', label: 'Title', type: 'text', visuallyExtractable: true },
      {
        key: 'genre',
        label: 'Genre',
        type: 'select',
        options: [
          'Fiction',
          'Non-Fiction',
          'Technical',
          'Reference',
          'Biography',
          'Science',
          'History',
        ],
        visuallyExtractable: false,
      },
      { key: 'isbn', label: 'ISBN', type: 'text', visuallyExtractable: true },
      {
        key: 'format',
        label: 'Format',
        type: 'select',
        options: ['Hardcover', 'Paperback', 'Spiral-bound'],
        visuallyExtractable: true,
      },
    ],
  },
  {
    id: 'cat_kitchen',
    name: 'Kitchen Items',
    description: 'Cookware, utensils, appliances, and kitchen accessories',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      { key: 'material', label: 'Material', type: 'text', visuallyExtractable: true },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      {
        key: 'dishwasher_safe',
        label: 'Dishwasher Safe',
        type: 'boolean',
        visuallyExtractable: false,
      },
    ],
  },
  {
    id: 'cat_clothing',
    name: 'Clothing',
    description: 'Apparel, shoes, and accessories',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      {
        key: 'size',
        label: 'Size',
        type: 'select',
        options: ['XS', 'S', 'M', 'L', 'XL', 'XXL'],
        visuallyExtractable: true,
      },
      { key: 'material', label: 'Material', type: 'text', visuallyExtractable: true },
      {
        key: 'clothing_type',
        label: 'Type',
        type: 'select',
        options: ['Shirt', 'Pants', 'Jacket', 'Shoes', 'Hat', 'Accessories'],
        visuallyExtractable: true,
      },
    ],
  },
  {
    id: 'cat_sports',
    name: 'Sports & Outdoor',
    description: 'Sports equipment, outdoor gear, and fitness items',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      {
        key: 'sport',
        label: 'Sport',
        type: 'select',
        options: ['Running', 'Cycling', 'Hiking', 'Swimming', 'Team Sports', 'Gym', 'Other'],
        visuallyExtractable: true,
      },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      {
        key: 'condition',
        label: 'Condition',
        type: 'select',
        options: ['New', 'Like New', 'Good', 'Fair', 'Worn'],
        visuallyExtractable: true,
      },
    ],
  },
  {
    id: 'cat_storage',
    name: 'Storage & Containers',
    description: 'Boxes, bins, totes, shelving, and organizational containers',
    metadataSchema: [
      { key: 'material', label: 'Material', type: 'text', visuallyExtractable: true },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      {
        key: 'container_type',
        label: 'Type',
        type: 'select',
        options: ['Box', 'Bin', 'Tote', 'Drawer', 'Shelf', 'Bag', 'Case'],
        visuallyExtractable: true,
      },
      { key: 'has_lid', label: 'Has Lid', type: 'boolean', visuallyExtractable: true },
      { key: 'stackable', label: 'Stackable', type: 'boolean', visuallyExtractable: true },
    ],
  },
  {
    id: 'cat_office',
    name: 'Office Supplies',
    description: 'Desk supplies, stationery, and office equipment',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
      {
        key: 'supply_type',
        label: 'Type',
        type: 'select',
        options: ['Writing', 'Paper', 'Filing', 'Desk Accessory', 'Tech Accessory'],
        visuallyExtractable: true,
      },
    ],
  },
  {
    id: 'cat_hobby',
    name: 'Hobbies & Crafts',
    description: 'Art supplies, craft materials, hobby equipment, and collectibles',
    metadataSchema: [
      { key: 'brand', label: 'Brand', type: 'text', visuallyExtractable: true },
      {
        key: 'hobby_type',
        label: 'Hobby',
        type: 'select',
        options: ['Art', 'Crafts', 'Music', 'Photography', 'Gaming', 'Collecting', 'Other'],
        visuallyExtractable: true,
      },
      { key: 'color', label: 'Color', type: 'text', visuallyExtractable: true },
    ],
  },
];

export const locations: LocationFixture[] = [
  { id: 'loc_garage', name: 'Garage', description: 'Main garage with workbench and storage' },
  { id: 'loc_kitchen', name: 'Kitchen', description: 'Kitchen cabinets and countertops' },
  { id: 'loc_office', name: 'Office', description: 'Home office and desk area' },
  {
    id: 'loc_bedroom_closet',
    name: 'Bedroom Closet',
    description: 'Primary bedroom walk-in closet',
  },
  { id: 'loc_living_room', name: 'Living Room', description: 'Main living room shelves and cabinets' },
  { id: 'loc_basement', name: 'Basement', description: 'Basement storage area' },
];

export function getCategoryById(id: string): CategoryFixture | undefined {
  return categories.find((c) => c.id === id);
}

export function getVisualFields(category: CategoryFixture): CategoryFixture['metadataSchema'] {
  return category.metadataSchema.filter((f) => f.visuallyExtractable);
}
