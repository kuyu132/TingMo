import type { Book } from '../types/book'

interface Props {
  book: Book
  onSelectChapter: (chapter: import('../types/book').Chapter) => void
  onBack: () => void
  highlightChapterId?: string
}

export function ChapterList({ book, onSelectChapter, onBack, highlightChapterId }: Props) {
  return (
    <section className="panel">
      <div className="panel-toolbar">
        <button type="button" className="btn ghost" onClick={onBack}>
          ← 返回书库
        </button>
      </div>
      <header className="book-header">
        <h2>{book.title}</h2>
        <p>{book.author}</p>
        {book.description && <p className="muted">{book.description}</p>}
      </header>
      <ol className="chapter-list">
        {book.chapters.map((ch, index) => (
          <li key={ch.id}>
            <button
              type="button"
              className={`chapter-item${highlightChapterId === ch.id ? ' active' : ''}`}
              onClick={() => onSelectChapter(ch)}
            >
              <span className="chapter-num">{index + 1}</span>
              <span className="chapter-title">{ch.title}</span>
            </button>
          </li>
        ))}
      </ol>
    </section>
  )
}
