import { useEffect, useState } from 'react'

type Priority = 'normal' | 'high'
type Task = { id: number; text: string; done: boolean; priority: Priority }
type Filter = 'all' | 'active' | 'done' | 'high'

const load = (): Task[] => {
  try {
    const raw = JSON.parse(localStorage.getItem('tasks') ?? '[]') as Array<Partial<Task>>
    return raw.map((t) => ({ priority: 'normal' as const, ...t }) as Task)
  } catch {
    return []
  }
}

const FILTERS: Array<{ key: Filter; label: string }> = [
  { key: 'all', label: 'All' },
  { key: 'active', label: 'Active' },
  { key: 'done', label: 'Done' },
  { key: 'high', label: 'High priority' },
]

export function App() {
  const [tasks, setTasks] = useState<Task[]>(load)
  const [draft, setDraft] = useState('')
  const [priority, setPriority] = useState<Priority>('normal')
  const [filter, setFilter] = useState<Filter>('all')

  useEffect(() => {
    localStorage.setItem('tasks', JSON.stringify(tasks))
  }, [tasks])

  const add = () => {
    const text = draft.trim()
    if (!text) return
    setTasks([...tasks, { id: Date.now(), text, done: false, priority }])
    setDraft('')
    setPriority('normal')
  }

  const visible = tasks.filter((t) => {
    if (filter === 'active') return !t.done
    if (filter === 'done') return t.done
    if (filter === 'high') return t.priority === 'high'
    return true
  })

  const open = tasks.filter((t) => !t.done).length

  return (
    <main>
      <h1>Task Tracker</h1>
      <p className="sub">{open} open · {tasks.length} total</p>

      <div className="row">
        <input
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && add()}
          placeholder="What needs doing?"
        />
        <select value={priority} onChange={(e) => setPriority(e.target.value as Priority)}>
          <option value="normal">Normal</option>
          <option value="high">High</option>
        </select>
        <button onClick={add}>Add</button>
      </div>

      <div className="chips">
        {FILTERS.map((f) => (
          <button
            key={f.key}
            className={`chip ${filter === f.key ? 'active' : ''}`}
            onClick={() => setFilter(f.key)}
          >
            {f.label}
          </button>
        ))}
      </div>

      <ul>
        {visible.map((t) => (
          <li key={t.id} className={t.done ? 'done' : ''}>
            <input
              type="checkbox"
              checked={t.done}
              onChange={() =>
                setTasks(tasks.map((x) => (x.id === t.id ? { ...x, done: !x.done } : x)))
              }
            />
            <span>{t.text}</span>
            {t.priority === 'high' && !t.done && <em className="badge">HIGH</em>}
            <button className="del" onClick={() => setTasks(tasks.filter((x) => x.id !== t.id))}>
              ×
            </button>
          </li>
        ))}
        {visible.length === 0 && <li className="empty">Nothing here.</li>}
      </ul>
    </main>
  )
}
