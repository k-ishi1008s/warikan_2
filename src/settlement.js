// 正の残高は受け取り、負の残高は支払い。端数はメンバーID順に配る。
export function calculateSettlement(expenses, payments = []) {
  const balances = new Map()
  const spent = new Map()
  function credit(id, amount) {
    balances.set(id, (balances.get(id) ?? 0) + amount)
  }

  for (const e of expenses) {
    const ids = (e.beneficiaries ?? []).map(Number).sort((a, b) => a - b)
    const amount = Number(e.amount_jpy)
    if (!ids.length || !amount) continue
    credit(Number(e.payer_member_id), amount)
    const base = Math.floor(amount / ids.length)
    const remainder = amount - base * ids.length
    ids.forEach((id, i) => {
      const share = base + (i < remainder ? 1 : 0)
      credit(id, -share)
      spent.set(id, (spent.get(id) ?? 0) + share)
    })
  }

  // 送金で変わるのは残高のみ。過去の出費を修正しても送金の事実は残す。
  for (const { from, to, amount } of payments) {
    credit(from, amount)
    credit(to, -amount)
  }

  const receivers = [], senders = []
  for (const [id, value] of balances) {
    if (value === 0) continue
    const group = value > 0 ? receivers : senders
    group.push({ id, due: Math.abs(value) })
  }
  const byAmount = (a, b) => b.due - a.due || a.id - b.id
  receivers.sort(byAmount)
  senders.sort(byAmount)
  const pending = []
  let i = 0
  for (const sender of senders) {
    while (sender.due > 0) {
      const receiver = receivers[i]
      const amount = Math.min(sender.due, receiver.due)
      pending.push({ from: sender.id, to: receiver.id, amount })
      sender.due -= amount
      receiver.due -= amount
      if (!receiver.due) i++
    }
  }
  return { pending, spent }
}

export const WALIGA_URL = 'https://waliga.vercel.app/'

export function paymentMessage(title, pending, nameOf) {
  const lines = pending.map(p =>
    `${nameOf(p.from)} → ${nameOf(p.to)}　¥${p.amount.toLocaleString('ja-JP')}`)
  if (!lines.length) lines.push('全員の精算が完了しました！')
  return [`【${title}｜精算】`, ...lines, '', WALIGA_URL].join('\n')
}

// 途中精算は支払人単位。相手が複数でも選択は一つにまとめる。
export function groupSenders(pending) {
  const groups = new Map()
  for (const row of pending) {
    if (!groups.has(row.from)) groups.set(row.from, { id: row.from, amount: 0, routes: [] })
    const group = groups.get(row.from)
    group.amount += row.amount
    group.routes.push(row)
  }
  return [...groups.values()]
}

// 入力中の選択を維持し、新規参加・離脱・再参加だけを反映する。
// 登録後は離脱中の人の一時選択を解除する。
export function expenseSelection(active, departed, previous, selected, payer, submitted = false) {
  const available = active.filter(id => !departed.includes(id))
  const next = active.filter(id => {
    if (departed.includes(id)) {
      return !submitted && previous?.departed.includes(id) && selected.includes(id)
    }
    return !previous || !previous.active.includes(id) || previous.departed.includes(id) || selected.includes(id)
  })
  const keepPayer = active.includes(payer) && (!departed.includes(payer) ||
    (!submitted && previous?.departed.includes(payer)))
  return {
    selected: next,
    payer: keepPayer ? payer : (available[0] ?? null)
  }
}
