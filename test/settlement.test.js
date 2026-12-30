import test from 'node:test'
import assert from 'node:assert/strict'
import { calculateSettlement, paymentMessage } from '../src/settlement.js'

const expense = (payer_member_id, amount_jpy, beneficiaries) =>
  ({ payer_member_id, amount_jpy, beneficiaries })
const dinner = expense(3, 9000, [1, 2, 3])
const paid = { from: 1, to: 3, amount: 3000 }
const other = { from: 2, to: 3, amount: 3000 }

test('完了後に本人の分だけが新たな未払いになり、個人利用額は送金で変わらない', () => {
  const expenses = [dinner, expense(3, 1000, [1, 3])]
  const { pending, spent } = calculateSettlement(expenses, [paid])
  assert.deepEqual(pending, [other, { from: 1, to: 3, amount: 500 }])
  assert.equal(spent.get(1), 3500)
  const undone = calculateSettlement(expenses)
  assert.deepEqual(undone.spent, spent)
  assert.equal(undone.pending[0].amount, 3500)
  assert.deepEqual(calculateSettlement(expenses, [paid, ...pending]).pending, [])
  const names = ['', '佐藤', '鈴木', '田中']
  assert.equal(paymentMessage('旅行', pending, id => names[id]),
    '【旅行｜精算】\n鈴木 → 田中　¥3,000\n佐藤 → 田中　¥500')
})

test('無関係の出費で完了した送金は復活しない', () => {
  assert.deepEqual(calculateSettlement([dinner, expense(3, 1000, [2,3])], [paid]).pending,
    [{ ...other, amount: 3500 }])
})

test('完了後に出費を削除すると返金が必要になる', () => {
  assert.deepEqual(calculateSettlement([], [paid]).pending, [{ from: 3, to: 1, amount: 3000 }])
})

test('同じ人が複数人に払う場合は未払いの相手が残る', () => {
  const expenses = [expense(2, 3000, [1]), expense(3, 2000, [1])]
  const { pending } = calculateSettlement(expenses, [{from: 1, to: 2, amount: 3000}])
  assert.deepEqual(pending, [{from: 1, to: 3, amount: 2000}])
})

test('端数はID順に配り、個人表示と精算で一致する', () => {
  const { pending, spent } = calculateSettlement([expense(3, 1000, [3, 2, 1])])
  assert.deepEqual([...spent.values()], [334,333,333])
  assert.deepEqual(pending, [{...paid, amount:334}, {...other, amount:333}])
})
