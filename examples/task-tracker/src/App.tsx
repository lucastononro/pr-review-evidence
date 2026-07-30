import { useEffect, useState } from 'react'

type Task = { id: number; text: string; done: boolean }

const load = (): Task[] => {
  try {
    return JSON.parse(localStorage.getItem('tasks') ?? '[]')
  } catch {
    return []
  }
}

export function App() {
  const [tasks, setTasks] = useState<Task[]>(load)
  const [draft, setDraft] = useState('')

  useEffect(() => {
    localStorage.setItem('tasks', JSON.stringify(tasks))
  }, [tasks])

  const add = () => {
    const text = draft.trim()
    if (!text) return
    setTasks([...tasks, { id: Date.now(), text, done: false }])
    setDraft('')
  }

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
        <button onClick={add}>Add</button>
      </div>

      <ul>
        {tasks.map((t) => (
          <li key={t.id} className={t.done ? 'done' : ''}>
            <input
              type="checkbox"
              checked={t.done}
              onChange={() =>
                setTasks(tasks.map((x) => (x.id === t.id ? { ...x, done: !x.done } : x)))
              }
            />
            <span>{t.text}</span>
            <button className="del" onClick={() => setTasks(tasks.filter((x) => x.id !== t.id))}>
              ×
            </button>
          </li>
        ))}
        {tasks.length === 0 && <li className="empty">No tasks yet.</li>}
      </ul>
    </main>
  )
}
