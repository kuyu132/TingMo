export type BookCategory = 'novel' | 'literature' | 'essay' | 'other'

export interface Chapter {
  id: string
  title: string
  content: string
}

export interface Book {
  id: string
  title: string
  author: string
  category: BookCategory
  description?: string
  chapters: Chapter[]
}

export interface ReadingProgress {
  bookId: string
  chapterId: string
  charIndex: number
}
