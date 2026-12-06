import {
  Apple,
  Baby,
  Cat,
  Coffee,
  Cookie,
  Droplets,
  Fish,
  Heart,
  Home,
  IceCream,
  Leaf,
  Milk,
  Package,
  Pill,
  ShoppingBasket,
  Snowflake,
  Sparkles,
  SprayCan,
  Utensils,
  Wine,
  type LucideIcon,
} from 'lucide-react'

export const FEATURED_ICON_KEYS = [
  'eco',
  'grocery',
  'dairy',
  'clean',
  'meat',
  'bakery',
  'drinks',
  'frozen',
  'fruit',
  'fish',
  'snack',
  'pets',
  'home',
  'health',
  'baby',
  'category',
] as const

export const PRESET_COLORS = [
  '#4CAF50',
  '#2196F3',
  '#FF9800',
  '#E91E63',
  '#9C27B0',
  '#00BCD4',
  '#795548',
  '#607D8B',
  '#FFC107',
  '#8BC34A',
  '#3F51B5',
  '#244B3C',
]

const ICON_MAP: Record<string, LucideIcon> = {
  eco: Leaf,
  grocery: ShoppingBasket,
  dairy: Droplets,
  milk: Milk,
  clean: SprayCan,
  soap: Sparkles,
  meat: Utensils,
  bakery: Cookie,
  drinks: Coffee,
  wine: Wine,
  frozen: Snowflake,
  ice: IceCream,
  pets: Cat,
  home: Home,
  fruit: Apple,
  fish: Fish,
  snack: Cookie,
  health: Pill,
  baby: Baby,
  heart: Heart,
  box: Package,
  category: Package,
}

export function iconFor(key?: string | null): LucideIcon {
  if (!key) return Package
  return ICON_MAP[key] ?? Package
}

export function parseColor(hex?: string | null, fallback = '#244B3C'): string {
  if (!hex) return fallback
  const h = hex.trim()
  if (/^#[0-9A-Fa-f]{6}$/.test(h)) return h
  if (/^[0-9A-Fa-f]{6}$/.test(h)) return `#${h}`
  return fallback
}

export function withAlpha(hex: string, alpha: number): string {
  const c = parseColor(hex)
  const r = parseInt(c.slice(1, 3), 16)
  const g = parseInt(c.slice(3, 5), 16)
  const b = parseInt(c.slice(5, 7), 16)
  return `rgba(${r},${g},${b},${alpha})`
}

const GUESS: Array<{ re: RegExp; icon: string; color: string }> = [
  { re: /fruta|verdura|hortal|eco/i, icon: 'fruit', color: '#4CAF50' },
  { re: /lácteo|leche|yogurt|queso/i, icon: 'dairy', color: '#2196F3' },
  { re: /limpieza|jabón|deterg/i, icon: 'clean', color: '#00BCD4' },
  { re: /carne|pollo|res|cerdo/i, icon: 'meat', color: '#E91E63' },
  { re: /pan|galleta|repost/i, icon: 'bakery', color: '#FF9800' },
  { re: /bebida|jugo|agua|vino/i, icon: 'drinks', color: '#9C27B0' },
  { re: /congel|hielo/i, icon: 'frozen', color: '#00BCD4' },
  { re: /pesc|marisc/i, icon: 'fish', color: '#3F51B5' },
  { re: /snack|dulce|choc/i, icon: 'snack', color: '#FFC107' },
  { re: /mascota|perro|gato/i, icon: 'pets', color: '#795548' },
  { re: /hogar|casa/i, icon: 'home', color: '#607D8B' },
  { re: /salud|farmac|medicina/i, icon: 'health', color: '#8BC34A' },
  { re: /beb[eé]|pa[nñ]al/i, icon: 'baby', color: '#E91E63' },
]

export function guessIcon(name: string): string {
  for (const g of GUESS) if (g.re.test(name)) return g.icon
  return 'category'
}

export function guessColor(name: string): string {
  for (const g of GUESS) if (g.re.test(name)) return g.color
  return '#244B3C'
}
