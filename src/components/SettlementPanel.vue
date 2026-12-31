<script setup>
import { computed, ref, watch, nextTick, onUnmounted } from 'vue'
import { calculateSettlement, paymentMessage, groupSenders } from '../settlement'

const props = defineProps({
  title: String, members: Array, nameOf: Function, expenses: Array,
  ledger: Object, failed: Boolean, busy: Boolean
})
const emit = defineEmits(['save', 'retry'])
const personal = ref(false)
const dialog = ref(null)
const choice = ref(null)
const checked = ref([])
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

const senders = computed(() => groupSenders(result.value.pending))
const routesKey = computed(() => JSON.stringify(result.value.pending))
const changed = computed(() => choice.value && (props.failed ||
  choice.value.revision !== props.ledger?.revision ||
  (!choice.value.row && choice.value.key !== routesKey.value)))

async function ask(row = null) {
  if (props.busy || !props.ledger || props.failed) return
  checked.value = []
  choice.value = { row, revision: props.ledger.revision, key: routesKey.value }
  await nextTick()
  dialog.value.showModal()
}

function confirmChange() {
  if (props.busy || changed.value || !dialog.value.open) return
  const { row, revision } = choice.value
  const payments = result.value.pending.filter(p => checked.value.includes(p.from))
  if (!row && !payments.length) return
  dialog.value.close()
  emit('save', { revision, ...(row ? { undo: row.id } : { payments }) })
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
          <span class="names">{{ label(row) }}</span>
          <div class="money">
            <strong>{{ yen(row.amount) }}<em v-if="row.id">完了</em></strong>
            <button v-if="row.id" class="more" :aria-label="label(row) + ' ' + yen(row.amount) + ' の完了を取り消す'"
              :disabled="busy" @click="ask(row)">•••</button>
          </div>
        </li>
      </ul>
      <slot />
      <button v-if="senders.length" class="midway" :disabled="busy" @click="ask()">
        <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor"
          stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <rect x="5" y="3" width="14" height="18" rx="2.5"/>
          <path d="M9 8h6M9 14l2 2 4-4"/>
        </svg>
        途中精算する
      </button>
    </template>

    <dialog ref="dialog" :class="{ sheet: choice && !choice.row && !changed }"
      aria-labelledby="settle-title" aria-describedby="settle-detail" @click.self="dialog.close()">
      <template v-if="choice">
        <template v-if="changed">
          <h3 id="settle-title">精算内容が変わりました</h3>
          <p id="settle-detail">最新の一覧を確認してください。</p>
          <button class="dismiss" @click="dialog.close()">閉じる</button>
        </template>
        <template v-else-if="choice.row">
          <h3 id="settle-title">完了を取り消しますか？</h3>
          <div id="settle-detail">
            {{ label(choice.row) }}　{{ yen(choice.row.amount) }}
            <small>{{ new Date(choice.row.created_at).toLocaleString('ja-JP') }} の記録</small>
            <small v-if="ledger.departed.includes(choice.row.from)">次の立て替えから{{ nameOf(choice.row.from) }}も自動で選ばれます。</small>
          </div>
          <div class="actions">
            <button autofocus @click="dialog.close()">キャンセル</button>
            <button :disabled="busy" @click="confirmChange">取り消す</button>
          </div>
        </template>
        <template v-else>
          <h3 id="settle-title">途中精算する人を選択</h3>
          <p id="settle-detail">選んだ人は精算済みになり、<br>次の立て替えから自動で外れます。</p>
          <div class="choices">
            <label v-for="sender in senders" :key="sender.id">
              <input type="checkbox" v-model="checked" :value="sender.id" :disabled="busy">
              <span class="names">
                {{ nameOf(sender.id) }}
                <small v-if="ledger.departed.includes(sender.id)">離脱中</small>
                <template v-if="sender.routes.length > 1">
                  <small v-for="part in sender.routes" :key="part.to">
                    {{ nameOf(part.to) }}へ {{ yen(part.amount) }}
                  </small>
                </template>
              </span>
              <strong>{{ yen(sender.amount) }}</strong>
            </label>
          </div>
          <div class="decision">
            <button @click="dialog.close()">キャンセル</button>
            <button :disabled="busy || !checked.length" @click="confirmChange">
              決定{{ checked.length ? '（' + checked.length + '人）' : '' }}
            </button>
          </div>
        </template>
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
.toolbar, .switch, li, .money, button, .actions, .choices label, .decision {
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

.names { overflow-wrap: anywhere; font-size: 15px; font-weight: 650; min-width: 0 }
.more { width: 44px; flex: none }
.money { margin-left: auto; gap: 3px }
strong { font-size: 18px; font-variant-numeric: tabular-nums; position: relative }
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
.midway { margin-top: 20px; width: 100%; gap: 7px; font-size: 15px; background: var(--soft) }
.dismiss { width: 100%; border-top: 1px solid #dbe2ed; border-radius: 0 }
#settle-detail { margin: 0 }
.sheet {
  width: min(100%, 520px);
  max-width: 100%;
  max-height: 88vh;
  max-height: 88dvh;
  margin: auto auto 0;
  padding: 10px 18px max(16px, env(safe-area-inset-bottom));
  border-radius: 22px 22px 0 0;
}
.sheet[open] { display: flex; flex-direction: column }
.sheet::before {
  content: ""; flex: none; margin: 0 auto 16px;
  width: 34px; height: 4px; border-radius: 20px; background: #e7ebf0;
}
.sheet #settle-detail { color: #637083; font-size: 13px; padding: 0 0 10px }
.choices { overflow-y: auto; overscroll-behavior: contain }
.choices label {
  cursor: pointer; gap: 12px; padding: 6px; min-height: 58px;
  border-bottom: 1px solid #e7ebf0; text-align: left;
}
.choices input {
  width: 21px; height: 21px; flex: none; margin: 0; padding: 0;
  accent-color: var(--blue); cursor: pointer;
}
.choices strong { margin-left: auto; font-size: 16px; white-space: nowrap }
.choices input:checked ~ strong { color: var(--blue) }
.choices small { font-weight: 400 }
.decision { margin-top: 18px; gap: 10px }
.decision button { flex: 1; background: #f5f6f8; color: var(--fg); min-width: 6em }
.decision button + button { flex: 2; background: var(--blue); color: #fff }
.decision button:disabled { opacity: .4 }
@media (max-width: 360px) {
  .panel { padding-inline: 10px }
  .copy { font-size: 12px }
  .names { font-size: 14px }
}
</style>
