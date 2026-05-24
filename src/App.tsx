import { useCallback, useMemo, useState } from 'react'
import { builtInBooks } from './data/books'
import type { Book, Chapter } from './types/book'
import { loadBooks, loadProgress, saveCustomBooks, saveProgress } from './utils/storage'
import { BookList } from './components/BookList'
import { ChapterList } from './components/ChapterList'
import { Reader } from './components/Reader'
import './App.css'

const builtInIds = new Set(builtInBooks.map((b) => b.id))

function App() {
  const [books, setBooks] = useState<Book[]>(() => loadBooks(builtInBooks))
  const [selectedBook, setSelectedBook] = useState<Book | null>(null)
  const [selectedChapter, setSelectedChapter] = useState<Chapter | null>(null)

  const progress = useMemo(() => loadProgress(), [])

  const handleSelectBook = useCallback((book: Book) => {
    setSelectedBook(book)
    setSelectedChapter(null)
  }, [])

  const handleSelectChapter = useCallback(
    (chapter: Chapter) => {
      setSelectedChapter(chapter)
      if (selectedBook) {
        saveProgress({ bookId: selectedBook.id, chapterId: chapter.id, charIndex: 0 })
      }
    },
    [selectedBook],
  )

  const handleBackToBooks = useCallback(() => {
    setSelectedBook(null)
    setSelectedChapter(null)
  }, [])

  const handleBackToChapters = useCallback(() => {
    setSelectedChapter(null)
  }, [])

  const handleImportBooks = useCallback((imported: Book[]) => {
    setBooks((prev) => {
      const map = new Map(prev.map((b) => [b.id, b]))
      for (const book of imported) {
        map.set(book.id, book)
      }
      const merged = Array.from(map.values())
      saveCustomBooks(merged, builtInIds)
      return merged
    })
  }, [])

  const resumeBook = progress
    ? books.find((b) => b.id === progress.bookId)
    : undefined

  return (
    <div className="app">
      <header className="app-header">
        <h1>听墨</h1>
        <p className="subtitle">TingMo · 选书 · 分章阅读 · 文本转语音</p>
      </header>

      <main className="app-main">
        {!selectedBook && (
          <BookList
            books={books}
            onSelect={handleSelectBook}
            onImport={handleImportBooks}
            resumeBook={resumeBook}
            resumeChapterId={progress?.chapterId}
          />
        )}

        {selectedBook && !selectedChapter && (
          <ChapterList
            book={selectedBook}
            onSelectChapter={handleSelectChapter}
            onBack={handleBackToBooks}
            highlightChapterId={progress?.bookId === selectedBook.id ? progress.chapterId : undefined}
          />
        )}

        {selectedBook && selectedChapter && (
          <Reader
            book={selectedBook}
            chapter={selectedChapter}
            onBack={handleBackToChapters}
          />
        )}
      </main>
    </div>
  )
}

export default App
