import { useRef } from 'react'
import type { Book } from '../types/book'

const categoryLabel: Record<Book['category'], string> = {
  novel: '小说',
  literature: '文学',
  essay: '散文',
  other: '其他',
}

interface Props {
  books: Book[]
  onSelect: (book: Book) => void
  onImport: (books: Book[]) => void
  resumeBook?: Book
  resumeChapterId?: string
}

export function BookList({ books, onSelect, onImport, resumeBook, resumeChapterId }: Props) {
  const fileRef = useRef<HTMLInputElement>(null)

  const handleFile = async (file: File) => {
    const text = await file.text()
    const data = JSON.parse(text) as Book | Book[]
    const list = Array.isArray(data) ? data : [data]
    for (const b of list) {
      if (!b.id || !b.title || !Array.isArray(b.chapters)) {
        alert('JSON 格式无效：需要 id、title、chapters 字段')
        return
      }
    }
    onImport(list)
    alert(`已导入 ${list.length} 本书`)
  }

  return (
    <section className="panel">
      <div className="panel-toolbar">
        <h2>书库</h2>
        <button type="button" className="btn secondary" onClick={() => fileRef.current?.click()}>
          导入 JSON
        </button>
        <input
          ref={fileRef}
          type="file"
          accept="application/json,.json"
          hidden
          onChange={(e) => {
            const f = e.target.files?.[0]
            if (f) handleFile(f).catch(() => alert('导入失败，请检查 JSON 格式'))
            e.target.value = ''
          }}
        />
      </div>

      {resumeBook && (
        <div className="resume-card">
          <span>继续阅读：</span>
          <button type="button" className="link" onClick={() => onSelect(resumeBook)}>
            {resumeBook.title}
            {resumeChapterId &&
              ` · ${resumeBook.chapters.find((c) => c.id === resumeChapterId)?.title ?? ''}`}
          </button>
        </div>
      )}

      <ul className="book-grid">
        {books.map((book) => (
          <li key={book.id}>
            <button type="button" className="book-card" onClick={() => onSelect(book)}>
              <span className="book-category">{categoryLabel[book.category]}</span>
              <h3>{book.title}</h3>
              <p className="book-author">{book.author}</p>
              {book.description && <p className="book-desc">{book.description}</p>}
              <p className="book-meta">{book.chapters.length} 章</p>
            </button>
          </li>
        ))}
      </ul>

      <details className="import-help">
        <summary>如何导入自己的书？</summary>
        <pre>{`{
  "id": "my-book",
  "title": "书名",
  "author": "作者",
  "category": "novel",
  "chapters": [
    { "id": "1", "title": "第一章", "content": "正文..." }
  ]
}`}</pre>
      </details>
    </section>
  )
}
