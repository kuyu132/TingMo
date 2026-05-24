import type { Book, ReadingProgress } from '../types/book'

const BOOKS_KEY = 'tingmo_books'
const PROGRESS_KEY = 'tingmo_progress'
const LEGACY_BOOKS_KEY = 'bookvoice_books'
const LEGACY_PROGRESS_KEY = 'bookvoice_progress'

function migrateLegacyKeysIfNeeded() {
  if (!localStorage.getItem(BOOKS_KEY) && localStorage.getItem(LEGACY_BOOKS_KEY)) {
    localStorage.setItem(BOOKS_KEY, localStorage.getItem(LEGACY_BOOKS_KEY)!)
  }
  if (!localStorage.getItem(PROGRESS_KEY) && localStorage.getItem(LEGACY_PROGRESS_KEY)) {
    localStorage.setItem(PROGRESS_KEY, localStorage.getItem(LEGACY_PROGRESS_KEY)!)
  }
}

export function loadBooks(builtIn: Book[]): Book[] {
  migrateLegacyKeysIfNeeded()
  try {
    const raw = localStorage.getItem(BOOKS_KEY)
    if (!raw) return builtIn
    const imported = JSON.parse(raw) as Book[]
    const ids = new Set(builtIn.map((b) => b.id))
    const custom = imported.filter((b) => !ids.has(b.id))
    return [...builtIn, ...custom]
  } catch {
    return builtIn
  }
}

export function saveCustomBooks(books: Book[], builtInIds: Set<string>) {
  const custom = books.filter((b) => !builtInIds.has(b.id))
  localStorage.setItem(BOOKS_KEY, JSON.stringify(custom))
}

export function loadProgress(): ReadingProgress | null {
  migrateLegacyKeysIfNeeded()
  try {
    const raw = localStorage.getItem(PROGRESS_KEY)
    return raw ? (JSON.parse(raw) as ReadingProgress) : null
  } catch {
    return null
  }
}

export function saveProgress(progress: ReadingProgress) {
  localStorage.setItem(PROGRESS_KEY, JSON.stringify(progress))
}
