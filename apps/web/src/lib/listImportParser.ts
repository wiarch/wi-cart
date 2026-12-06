export type ImportedLine = {
  name: string
  category?: string | null
  qty: number
  unitAbbr?: string | null
  price?: number | null
  note?: string | null
}

export type ParsedListImport = {
  title: string | null
  lines: ImportedLine[]
}

const itemRe =
  /^(.+?)\s*\(\s*([\d.,]+)\s*([^\s()]+)\s*\)\s*(?:-\s*\$\s*([\d.,]+))?$/
const priceOnlyRe = /^(.+?)\s*-\s*\$\s*([\d.,]+)$/
const noteRe = /^nota\s*:\s*(.*)$/i
const letterRe = /[A-ZÁÉÍÓÚÑ]/
const bulletRe = /^[\s\-–—•*·]+/
const footerRe = /lista generada por|softlist|generada por la aplicaci/i

export function stripImportBullet(raw: string) {
  return raw.replace(bulletRe, '').trim()
}

function isCategoryHeader(line: string) {
  return !line.includes('$') && line === line.toUpperCase() && letterRe.test(line)
}

function parseNum(s: string) {
  const n = Number(s.replace(',', '.'))
  return Number.isFinite(n) ? n : null
}

/** SoftList: first free line = list title (not product). */
export function parseListImport(text: string): ParsedListImport {
  const out: ImportedLine[] = []
  let title: string | null = null
  let category: string | null = null

  for (const raw of text.split('\n')) {
    let line = raw.trim()
    if (!line) continue
    if (footerRe.test(line)) continue

    line = stripImportBullet(line)
    if (!line) continue

    const note = line.match(noteRe)
    if (note) {
      const value = (note[1] ?? '').trim()
      if (out.length && value) {
        const last = out[out.length - 1]
        last.note = last.note ? `${last.note}; ${value}` : value
      }
      continue
    }

    const item = line.match(itemRe)
    if (item) {
      out.push({
        name: stripImportBullet(item[1]!),
        category,
        qty: parseNum(item[2]!) ?? 1,
        unitAbbr: item[3]!.toLowerCase(),
        price: item[4] == null ? null : parseNum(item[4]),
      })
      continue
    }

    const priced = line.match(priceOnlyRe)
    if (priced) {
      out.push({
        name: stripImportBullet(priced[1]!),
        category,
        qty: 1,
        price: parseNum(priced[2]!),
      })
      continue
    }

    if (isCategoryHeader(line)) {
      category = line
      continue
    }

    if (title == null && category == null && out.length === 0) {
      title = line
      continue
    }

    out.push({ name: line, category, qty: 1 })
  }

  return { title, lines: out }
}
