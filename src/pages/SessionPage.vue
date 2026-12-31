<script setup>
import { expenseSelection } from '../settlement'
import SettlementPanel from '../components/SettlementPanel.vue'
import { onMounted, onUnmounted, ref, computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { createClient } from '@supabase/supabase-js'

const route = useRoute(); const router = useRouter()
const sessionId = route.params.id; const token = route.params.token

// token をヘッダに入れたクライアント（RLS用）
const db = createClient(
  import.meta.env.VITE_SUPABASE_URL,
  import.meta.env.VITE_SUPABASE_ANON_KEY,
  {
    global: { headers: { 'x-session-token': String(token) } },
    auth: { persistSession: false, autoRefreshToken: false }
  }
)

// 追加：セッションの情報を保持
const session = ref(null)     // { id, title, created_at }

const everyone = ref([])
const members = computed(() => everyone.value.filter(m => m.active))
const ledger = ref(null)
const ledgerError = ref(false)
const saving = ref(false)
let request = 0
let channel
const expenses = ref([])
const memo = ref(''); const amount = ref(null)
const payerId = ref(null); const selected = ref([])
const departed = computed(() => ledger.value?.departed ?? [])
const present = computed(() => members.value.filter(m => !departed.value.includes(m.id)))
const absent = computed(() => members.value.filter(m => departed.value.includes(m.id)))
const notice = ref('')
const ready = computed(() => ledger.value && !ledgerError.value && !saving.value)
let previous = null

function applyLedger(data, submitted = false) {
  if (ledger.value && data.revision < ledger.value.revision) return
  const active = members.value.map(m => m.id)
  const next = expenseSelection(active, data.departed, previous, selected.value, payerId.value, submitted)
  ledger.value = data
  selected.value = next.selected
  payerId.value = next.payer
  previous = { active, departed: data.departed }
}

async function loadAll() {
  const current = ++request
  const [s, m, e, history] = await Promise.all([
    db.from('sessions').select('id,title,created_at').eq('id', sessionId).eq('token', token).single(),
    db.from('members').select('id,name,active').eq('session_id', sessionId).order('id'),
    db.from('expenses').select('id,payer_member_id,amount_jpy,beneficiaries,memo,created_at')
      .eq('session_id', sessionId).order('created_at', { ascending: false }),
    db.rpc('midway_settlements', { p_session: sessionId })
  ])
  if (current !== request) return
  if (s.error || !s.data) {
    if (s.error?.code === 'PGRST116') {
      alert('セッションが見つかりません')
      router.push('/')
    } else ledgerError.value = true
    return
  }
  session.value = s.data
  ledgerError.value = Boolean(m.error || e.error || history.error || !history.data)
  if (m.error || e.error) return
  everyone.value = m.data
  expenses.value = e.data
  if (!ledgerError.value) applyLedger(history.data)
}

async function saveChange(change, revision, message = '') {
  if (!ready.value) return
  saving.value = true
  notice.value = ''
  try {
    const { data, error } = await db.rpc('midway_settlements', {
      p_session: sessionId, p_revision: revision, ...change
    })
    if (error || !data) {
      await loadAll()
      alert(error?.code === 'PT409'
        ? '精算内容が変わりました。最新の金額と参加者を確認してください。'
        : '保存結果を確認できませんでした。一覧を確認してください。')
      return
    }
    if (change.p_expense) {
      amount.value = null
      memo.value = ''
    }
    applyLedger(data, Boolean(change.p_expense))
    notice.value = message
    channel?.send({ type: 'broadcast', event: 'payments-changed', payload: {} })
    await loadAll()
  } finally {
    saving.value = false
  }
}

function savePayment({ payments, revision, undo }) {
  if (undo) return saveChange({ p_undo: undo }, revision, '精算を取り消しました')
  const batch = {
    payments,
    expenses: Object.fromEntries(expenses.value.map(e =>
      [e.id, [e.payer_member_id, e.amount_jpy, e.beneficiaries]]))
  }
  const senders = [...new Set(payments.map(p => p.from))]
  return saveChange({ p_batch: batch }, revision,
    senders.map(nameOf).join('・') + 'の精算が完了しました')
}

function rejoin(member) {
  if (!ready.value || !confirm(member.name + 'を参加に戻しますか？次の立て替えから自動で選択されます。')) return
  return saveChange({ p_rejoin: member.id }, ledger.value.revision, member.name + 'が再参加しました')
}

function addExpense() {
  if (!ready.value) return
  if (!Number.isSafeInteger(amount.value) || amount.value < 1 || !payerId.value || !selected.value.length) {
    alert('立て替えた人、割り勘する人、金額を確認してください。')
    return
  }
  const text = memo.value.trim()
  return saveChange({ p_expense: {
    payer_member_id: payerId.value,
    amount_jpy: amount.value,
    beneficiaries: selected.value,
    memo: text && !text.endsWith('代') ? text + '代' : text || null
  } }, ledger.value.revision)
}

function nameOf(id){ return everyone.value.find(m=>m.id===id)?.name ?? `#${id}` }

//合計と一人当たり
const totalAmount = computed(()=>
  (expenses.value ??[]).reduce((sum,e)=>sum + (e?.amount_jpy ?? 0),0)
)
// active=trueの人数
const headcount = computed(() => (members.value ?? []).length)
const perPersonAmount = computed(() =>
  headcount.value > 0 ? Math.floor(totalAmount.value / headcount.value) : 0
)

const fmtJPY = (n) =>
  Number(n).toLocaleString('ja-JP', { style: 'currency', currency: 'JPY', maximumFractionDigits: 0 })

const fmtDate = (d) =>
  d ? new Date(d).toLocaleDateString('ja-JP', { month: 'numeric', day: 'numeric' }) : ''

const initials = (full) => {
  const s = String(full ?? '').trim()
  if (!s) return '?'
  // 和文は先頭1文字、英字は先頭1～2文字（例: "Ishibashi Koutarou" -> "IK"）
  const ja = s[0]
  const en = s.split(/\s+/).map(w => w[0]).join('').slice(0,2)
  return /[^\x00-\x7F]/.test(s) ? ja : en
}

const createdLabel = computed(() => {
  const d = session.value?.created_at
  if (!d) return ''
  return new Date(d).toLocaleDateString('ja-JP', { year:'numeric', month:'short', day:'numeric' })
})

function copyLink(){ 
  const msg = `会計はここに全部つっこむように！！ 夜露死苦
  ${location.href}`
  navigator.clipboard.writeText(msg).then(()=>alert('コピー完了！すぐにLINEで共有！！')) 
}

function onVisible() {
  if (!document.hidden) loadAll()
}
onMounted(() => {
  loadAll()
  document.addEventListener('visibilitychange', onVisible)
  channel = db.channel(`session-${sessionId}`)
    .on('postgres_changes',{event:'*',schema:'public',table:'expenses',filter:`session_id=eq.${sessionId}`}, loadAll)
    .on('postgres_changes',{event:'*',schema:'public',table:'members',filter:`session_id=eq.${sessionId}`}, loadAll)
    .on('broadcast', { event: 'payments-changed' }, loadAll)
    .subscribe(status => {
      if (status === 'SUBSCRIBED') loadAll()
    })
})
onUnmounted(() => {
  request++
  document.removeEventListener('visibilitychange', onVisible)
  if (channel) db.removeChannel(channel)
})
</script>

<template>
  <main class="container" style="display:flex; flex-direction:column; gap:14px;">
    <!-- ここが新規：セッション名と作成日 -->
    <div class="card" v-if="session">
      <div style="display:flex; align-items:center; justify-content:space-between; gap:8px;">
        <div style="min-width:0">
          <div class="small">作成日: {{ createdLabel }}</div> <!-- 作成日 -->
          <h3 style="margin:0; display:flex; align-items:flex-start; gap:6px; white-space:normal; width: 100%; overflow-wrap: break-word;">
            <span style="flex:1 1 auto; overflow-wrap: break-word;">{{ session.title || 'セッション' }}</span>
            <!-- 編集ページへ遷移 -->
            <button class="icon-btn-quiet" @click="$router.push(`/s/${sessionId}/${token}/edit`)" title="編集">✏️</button>
          </h3>
          <div class="small">{{ present.map(m => m.name).join('・') }}</div>
          <div v-if="absent.length" class="absent">
            <button v-for="m in absent" :key="m.id" :disabled="!ready" @click="rejoin(m)"
              :aria-label="m.name + '（離脱中）を参加に戻す'">{{ m.name }}（離脱中）</button>
          </div>
        </div>
        <div class="row" style="gap:8px; flex-shrink:0;">
          <button class="ghost" @click="copyLink">共有</button>
        </div>
      </div>
    </div>

    <fieldset class="maincard bill-input" :disabled="!ready">
      <!-- ① 文章UI：Xが Yの Z代を払って ¥A かかった -->
      <div class="sentence">

        <!-- 1行目：支払者 -->
        <select v-model.number="payerId" class="in-sent select">
          <option disabled :value="null">立て替えた人</option>
          <option v-for="m in members" :key="m.id" :value="m.id">{{ m.name }}{{ departed.includes(m.id) ? '（離脱中）' : '' }}</option>
        </select>
        <span class="in-sent">が</span>

        <!-- 改行（強制） -->
        <span class="br"></span>

        <!-- 2行目：受益者（メンバー選択のみ） -->
        <div class="in-sent chip-list tight">
          <label v-for="m in members" :key="m.id" class="chip small">
            <input type="checkbox" :value="m.id" v-model="selected" />
            <span>{{ m.name }}{{ departed.includes(m.id) ? '（離脱中）' : '' }}</span>
          </label>
        </div>
        <small v-if="absent.length" class="away-hint">離脱中の人も今回だけ選べます。</small>

        <!-- 改行（強制） -->
        <span class="br"></span>

        <!-- 3行目：「の」から続く -->
        <span class="in-sent">の</span>

        <div class="in-sent input-suffix">
          <input v-model="memo" placeholder="夕食" class="in-sent input" />
          <span class="suffix">代</span>
        </div>

        <span class="in-sent">を払って</span>

        <div class="in-sent input-prefix">
          <span class="prefix">¥</span>
          <input type="number" v-model.number="amount" min="1" inputmode="numeric"
                placeholder="3000" class="in-sent input num" />
        </div>

        <span class="in-sent">かかった</span>
      </div>

      <div class="spacer"></div>

      <!-- 送信 -->
      <button class="btn-register big" @click="addExpense" style="width:100%;">登録する</button>
    </fieldset>

    <SettlementPanel
      :title="session?.title" :expenses="expenses" :members="members" :name-of="nameOf"
      :ledger="ledger" :failed="ledgerError" :busy="saving"
      @save="savePayment" @retry="loadAll"
    >
      <div class="settle-summary split2 badges">
        <div class="col left">
          <span class="badge-circle total">計</span>
          <span class="amount total">{{ fmtJPY(totalAmount) }}</span>
        </div>
        <div class="col right">
          <span class="badge-pill per">1人</span>
          <span class="amount per">{{ fmtJPY(perPersonAmount) }}</span>
        </div>
      </div>
    </SettlementPanel>
    <div v-if="notice" role="status" class="feedback">{{ notice }}</div>

    <div class="card card--frameless">
      <div class="section">
        <h5 style="margin:0 0 6px;">立て替え履歴</h5>
      </div>
      <ul class="expense-cards">
      <li v-for="(e,i) in expenses" :key="e.id ?? i" class="expense-item">
        <div class="left">
          <div class="title-row">
            <b class="title">
                {{ e.memo ?? '（無題）' }}
            </b>
            <button class="icon-btn-quiet"
              @click="e?.id ? $router.push(`/s/${sessionId}/${token}/expense/${e.id}/edit`) : alert('この履歴は編集できません')"
              title="編集"
            >✏️</button>
          </div>

          <div class="meta">
            {{ nameOf(e.payer_member_id) }} が立て替え（{{ fmtDate(e.created_at) }}）
          </div>

          <div class="chips">
            <span class="mini-chip" v-for="bid in e.beneficiaries" :key="bid">
              {{ initials(nameOf(bid)) }}
            </span>
          </div>
        </div>

        <div class="right amount">{{ fmtJPY(e.amount_jpy) }}</div>
      </li>
    </ul>
    </div>
  </main>
</template>

<style scoped>
.bill-input { margin: 0; min-width: 0; width: 100% }
.absent { display: flex; flex-wrap: wrap; gap: 0 8px }
.absent button {
  padding: 0; min-height: 36px; background: transparent;
  color: #155dc4; font-size: 13px; font-weight: 500; text-decoration: underline;
}
.away-hint { flex-basis: 100%; font-size: 13px; color: #67452d }
.feedback { margin-top: -14px; text-align: center; font-size: 13px; color: #546478; overflow-wrap: anywhere }
</style>
