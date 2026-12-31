import test from 'node:test'
import assert from 'node:assert/strict'
import { calculateSettlement, paymentMessage, groupSenders, expenseSelection } from '../src/settlement.js'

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
  assert.equal(paymentMessage('旅行', pending, id => names[id], 'https://waliga.test/s/1/abc'),
    '【旅行｜精算】\n鈴木 → 田中　¥3,000\n佐藤 → 田中　¥500\n\nhttps://waliga.test/s/1/abc')
})

test('全員精算済みのコピーでも空行の後にイベントの共有URLを付ける', () => {
  assert.equal(paymentMessage('旅行', [], id => id, 'https://waliga.test/s/2/xyz'),
    '【旅行｜精算】\n全員の精算が完了しました！\n\nhttps://waliga.test/s/2/xyz')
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

test('支払人だけをまとめ、複数人の選択で各人の全経路を記録できる', () => {
  const routes = [{from: 1, to: 3, amount: 500}, {from: 1, to: 4, amount: 200}, {from: 2, to: 4, amount: 300}]
  const groups = groupSenders(routes)
  assert.deepEqual(groups.map(g => [g.id, g.amount]), [[1,700],[2,300]])
  assert.deepEqual(groups.flatMap(g => g.routes), routes)
  assert.deepEqual(groupSenders([]), [])
})

test('同時離脱・再読み込み・今回だけの参加・再参加でメンバー選択を更新する', () => {
  const active = [1,2,3,4]
  const departed = [1,2]
  const previous = {active, departed}
  assert.deepEqual(expenseSelection(active, departed, null, [], null), {selected:[3,4],payer:3})
  assert.deepEqual(expenseSelection(active, departed, {active,departed:[]}, [1,2,3], 1),
    {selected:[3],payer:3})
  assert.deepEqual(expenseSelection(active, departed, previous, [1,3,4], 1), {selected:[1,3,4],payer:1})
  assert.deepEqual(expenseSelection(active, departed, previous, [1,3,4], 1, true),
    {selected:[3,4],payer:3})
  assert.deepEqual(expenseSelection(active, [2], previous, [3,4], 4), {selected:[1,3,4],payer:4})
  assert.deepEqual(expenseSelection(active, active, null, [], null), {selected:[],payer:null})
})

test('2人の途中精算の後、対象に入れた人だけに追加の差額が発生する', () => {
  const pending = calculateSettlement([dinner,expense(3,600,[3]),expense(3,900,[1,2,3])],[paid,other]).pending
  assert.deepEqual(pending,[{...paid,amount:300},{...other,amount:300}])
})
