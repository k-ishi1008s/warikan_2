<script setup>
import { computed, ref, watch, nextTick, onUnmounted } from 'vue'
import { calculateSettlement, paymentMessage } from '../settlement'

const props = defineProps({
  title: String, members: Array, nameOf: Function, expenses: Array,
  ledger: Object, failed: Boolean, busy: Boolean
})
const emit = defineEmits(['save', 'retry'])
const personal = ref(false)
const dialog = ref(null)
const choice = ref(null)
const fallback = ref('')
const copyField = ref(null)
const copied = ref(false)
let timer
const yen = n => '¥' + n.toLocaleString('ja-JP')
const label = row => props.nameOf(row.from) + ' → ' + props.nameOf(row.to)
const result = computed(() => calculateSettlement(props.expenses, props.ledger?.payments))
const people = computed(() => props.members.map(m => ({
  id: m.id, name: m.name, amount: result.value.spent.get(m.id) ?? 0
})).sort((a, b) => b.amount - a.amount))
const message = computed(() => paymentMessage(props.title, result.value.pending, props.nameOf))
const rows = computed(() => [...result.value.pending, ...(props.ledger?.payments ?? [])])

function ask(row) {
  choice.value = { row, undo: row.id != null, revision: props.ledger.revision }
  dialog.value.showModal()
}
const changed = computed(() => {
  if (!choice.value) return false
  const { row, revision, undo } = choice.value
  return props.failed || revision !== props.ledger?.revision ||
    (!undo && !result.value.pending.some(p =>
      p.from === row.from && p.to === row.to && p.amount === row.amount))
})
function confirmChange() {
  if (props.busy || changed.value || !dialog.value.open) return
  dialog.value.close()
  emit('save', choice.value)
}

async function copy() {
  const text = message.value
  try {
    await navigator.clipboard.writeText(text)
    if (text !== message.value) return
    copied.value = true
    fallback.value = ''
    clearTimeout(timer)
    timer = setTimeout(() => { copied.value = false }, 1800)
  } catch {
    if (text !== message.value) return
    fallback.value = text
    await nextTick()
    copyField.value?.select()
  }
}
watch([message, personal], () => { fallback.value = ''; copied.value = false })
onUnmounted(() => clearTimeout(timer))
</script>

<template>
  <section class="panel" aria-label="精算と個人の利用額">
    <div class="toolbar">
      <div class="switch" role="group" aria-label="表示の切り替え">
        <button :aria-pressed="!personal" @click="personal = false">精算</button>
        <button :aria-pressed="personal" @click="personal = true">個人</button>
      </div>
      <button v-if="!personal && ledger && !failed" class="copy" :disabled="busy"
        aria-live="polite" @click="copy">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor"
          stroke-width="1.9" aria-hidden="true">
          <rect x="8" y="8" width="13" height="13" rx="3"/>
          <path d="M15 5V4a2 2 0 0 0-2-2H5a3 3 0 0 0-3 3v8a2 2 0 0 0 2 2h1"/>
        </svg>
        {{ copied ? 'コピー済み' : result.pending.length ? '未払いをコピー' : '結果をコピー' }}
      </button>
    </div>

    <template v-if="personal">
      <h4>個人ごとの利用額</h4>
      <ul>
        <li v-for="p in people" :key="p.id">
          <span class="names">{{ p.name }}</span><strong>{{ yen(p.amount) }}</strong>
        </li>
      </ul>
    </template>
    <div v-else-if="failed" class="notice" role="alert">
      精算情報を取得できませんでした。<button @click="emit('retry')">再読み込み</button>
    </div>
    <div v-else-if="!ledger" class="notice">精算情報を読み込み中…</div>
    <template v-else>
      <label v-if="fallback" class="notice">
        下のテキストを選択してコピーしてください。
        <textarea ref="copyField" readonly rows="4" :value="fallback"></textarea>
      </label>
      <div v-if="!result.pending.length" class="notice" role="status">
        {{ rows.length ? '全員の精算が完了しました' : '精算は不要です' }}
      </div>
      <ul aria-label="精算ルート">
        <li v-for="row in rows" :key="row.id ?? row.from + '-' + row.to" :class="{ paid: row.id }">
          <div class="who">
            <span class="names">{{ label(row) }}</span>
            <button class="status" :disabled="!!row.id || busy" @click="ask(row)"
              :aria-label="label(row) + ' ' + yen(row.amount) + (row.id ? ' 支払い済み' : ' 払った')">
              <span>{{ row.id ? '支払い済み' : '払った' }}</span>
            </button>
          </div>
          <div class="money">
            <strong>{{ yen(row.amount) }}<em v-if="row.id" aria-hidden="true">完了</em></strong>
            <button v-if="row.id" class="more" :aria-label="label(row) + ' の完了を取り消す'"
              :disabled="busy" @click="ask(row)">•••</button>
          </div>
        </li>
      </ul>
      <slot />
    </template>

    <dialog ref="dialog" aria-labelledby="settle-title" aria-describedby="settle-detail">
      <template v-if="choice">
        <h3 id="settle-title">{{ changed ? '精算内容が変わりました' :
          choice.undo ? '完了を取り消しますか？' : '支払いましたか？' }}</h3>
        <div id="settle-detail">
          <template v-if="changed">一覧を確認して、もう一度操作してください。</template>
          <template v-else>
            {{ label(choice.row) }}　{{ yen(choice.row.amount) }}
            <small v-if="choice.undo">
              {{ new Date(choice.row.created_at).toLocaleString('ja-JP') }} の記録
            </small>
          </template>
        </div>
        <div class="actions">
          <button autofocus @click="dialog.close()">{{ changed ? '閉じる' : 'キャンセル' }}</button>
          <button v-if="!changed" :disabled="busy" @click="confirmChange">
            {{ choice.undo ? '取り消す' : '完了' }}
          </button>
        </div>
      </template>
    </dialog>
  </section>
</template>

<style scoped>
.panel {
  --blue: #155dc4;
  --soft: #edf4ff;
  min-width: 0;
  padding: 8px 12px 12px;
}
.toolbar, .switch, li, .who, .money, button, .actions {
  display: flex;
  align-items: center;
}
.toolbar, li { justify-content: space-between; flex-wrap: wrap; gap: 4px }
button {
  justify-content: center;
  background: transparent;
  color: var(--blue);
  font-size: 14px;
  font-weight: 600;
  min-height: 44px;
  padding: 0;
  cursor: pointer;
  touch-action: manipulation;
}
button:disabled { cursor: default }
button:active:not(:disabled) { opacity: .65 }
.switch { gap: 4px; margin-left: -8px }
.switch button {
  position: relative;
  width: 48px;
  color: #697383;
  font-size: 13px;
  font-weight: 500;
}
.switch [aria-pressed=true] { color: var(--fg); font-weight: 700 }
.switch [aria-pressed=true]::after {
  content: "";
  position: absolute;
  bottom: 4px;
  width: 24px;
  height: 2px;
  border-radius: 2px;
  background: currentColor;
}
.copy { gap: 5px; font-size: 13px }
h4, .notice { font-size: 13px; color: #546478; margin: 14px 0 4px; display: block }
.notice button { display: inline-flex; padding: 0 6px }
textarea { margin-top: 8px }
ul { list-style: none; padding: 0; margin: 8px 0 0 }
li { min-height: 58px; border-bottom: 1px solid #e7edf6; padding: 4px 0 }
.who { min-width: 0; flex: 1 1 auto; max-width: 100% }
.names { overflow-wrap: anywhere; font-size: 15px; font-weight: 650; min-width: 0 }
.more { width: 44px; flex: none }
.status {
  flex: none;
  margin-left: 7px;
  color: #40638a;
  font-size: 12px;
  font-weight: 500;
  white-space: nowrap;
}
.status span {
  border-radius: 999px;
  background: var(--soft);
  padding: 0 10px;
  line-height: 27px;
}
.money { margin-left: auto; gap: 3px }
strong { font-size: 18px; font-variant-numeric: tabular-nums; position: relative }
.paid .status { opacity: 1 }
.paid .status span { background: #f1f3f5; color: #606b79 }
.paid .names { color: #637083 }
.paid strong { color: #7c8796; margin-top: 9px }
.more { letter-spacing: 1px; margin-right: -9px }
em {
  position: absolute; left: 50%; top: 0; transform: translate(-50%,-64%) rotate(-9deg);
  white-space: nowrap; font-size: 12px; font-style: normal; letter-spacing: .08em;
  padding: 0 4px; border: 1.5px solid; border-radius: 5px; color: var(--blue); background: #ffffffce;
}
dialog {
  width: min(290px, 90%); border: 0; border-radius: 20px; padding: 22px 0 0;
  text-align: center; color: var(--fg); overflow-wrap: anywhere;
}
dialog::backdrop { background: #101d355c }
h3 { margin: 0 12px 6px; font-size: 17px }
#settle-detail { padding: 0 16px 20px; font-size: 14px }
small { display: block; color: #57677a; margin-top: 4px }
.actions { border-top: 1px solid #dbe2ed }
.actions button { flex: 1; font-size: 16px; min-height: 48px; border-radius: 0 }
.actions button + button { border-left: 1px solid #dbe2ed }
.actions button:first-child { font-weight: 400 }
@media (max-width: 360px) {
  .panel { padding-inline: 10px }
  .copy { font-size: 12px }
  .names { font-size: 14px }
  .status span { padding-inline: 7px }
}
</style>
