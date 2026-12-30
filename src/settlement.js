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

export function paymentMessage(title, pending, nameOf) {
  const lines = pending.map(p =>
    `${nameOf(p.from)} → ${nameOf(p.to)}　¥${p.amount.toLocaleString('ja-JP')}`)
  if (!lines.length) lines.push('全員の精算が完了しました！')
  return [`【${title}｜精算】`, ...lines].join('\n')
}
