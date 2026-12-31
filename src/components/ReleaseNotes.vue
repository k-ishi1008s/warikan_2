<script setup>
import { ref } from 'vue'

const expanded = ref(false)
const notes = ref(null)

function closeNotes() {
  notes.value.open = false
  notes.value.querySelector('summary').focus({ preventScroll: true })
  notes.value.scrollIntoView({ block: 'nearest' })
}
</script>

<template>
  <footer class="container">
    <details ref="notes" class="release" @toggle="expanded = $event.target.open">
      <summary>waliga ver.2.0 <span>リリースノート</span></summary>

      <article v-if="expanded">
        <header>
          <div class="edition">waliga <span>ver.2.0</span></div>
          <h2>「あとで払う」の<br>「あと」を実装しました。</h2>
          <p>これまでのwaligaは、誰が誰にいくら払うかを決めたあと、いちばん大事なところで帰っていました。今回から、もうちょい残ります。</p>
          <p class="key">画像のオレンジの枠がタップする場所です。</p>
        </header>

        <section>
          <h3>お金を渡してから「払った」</h3>
          <p>忘年会で鈴木さんが唐揚げ代2,400円を立て替えました。田中さんと2人で割り勘です。</p>
          <p>イベントの<strong>「精算」</strong>を開くと、矢印の左が払う人、右が受け取る人。田中さんが鈴木さんに1,200円を渡したら、名前の横の<strong>「払った」</strong>をタップ。</p>
          <figure class="shot payment">
            <img src="/guide/payment.png" width="716" height="358" alt="田中から鈴木へ1,200円。名前の右にある「払った」ボタン">
          </figure>
          <p class="aside">ボタンを押してもお金は動きません。そこだけはほんまに各自でお願いします。</p>
        </section>

        <section>
          <h3>相手と金額を確かめて「完了」</h3>
          <p>「支払いましたか？」と聞かれたら、名前と金額をもう一度確認。合っていれば<strong>「完了」</strong>を押します。</p>
          <figure class="shot popup confirm">
            <img src="/guide/confirm.png" width="580" height="292" alt="確認画面で「田中 → 鈴木　¥1,200」を確認し、右下の「完了」を押す">
          </figure>
          <p>ボタンが「支払い済み」に変わり、金額に「完了」の印が付いたら記録完了。同じイベントを開いた人にも見えます。</p>
          <figure class="shot">
            <img src="/guide/paid.png" width="716" height="426" alt="1,200円が支払い済みになり、全員の精算が完了した画面">
          </figure>
        </section>

        <section>
          <h3>二次会は、ポテトの分だけ</h3>
          <p>「もう何も入らん」と言った2人が、ポテトを注文。鈴木さんがまた600円立て替えました。</p>
          <p>同じイベントで立て替えた人を鈴木さんにして、食べた2人を選択。ポテト代600円を入力して<strong>「登録する」</strong>をタップします。</p>
          <figure class="shot expense">
            <img src="/guide/expense.png" width="716" height="530" alt="鈴木が田中と鈴木のポテト代600円を払ったと入力し、下の「登録する」を押す">
          </figure>
          <p>新たに払うのは半分の<strong>300円だけ</strong>。下の1,200円は支払い済みのままです。</p>
          <figure class="shot">
            <img src="/guide/difference.png" width="716" height="474" alt="上の行は未払いの300円、下の行は支払い済みの1,200円">
          </figure>
          <p class="aside">一次会の唐揚げ、ここでまさかの再登場。履歴だけです。ご安心ください。</p>
        </section>

        <section>
          <h3>LINEには未払い分だけ</h3>
          <p>「精算」の右上で<strong>「未払いをコピー」</strong>をタップ。「コピー済み」に変わったら、LINEのグループに貼り付けます。</p>
          <figure class="shot strip copy">
            <img src="/guide/copy.png" width="668" height="90" alt="精算タブの右にある「未払いをコピー」ボタン">
          </figure>
          <div class="message">
            <small>貼り付けるとこうなります</small>
            【忘年会｜精算】<br>田中 → 鈴木　¥300
          </div>
          <p class="aside">「急がんでええよ〜」の「〜」の数は口座残高とご相談ください。</p>
        </section>

        <section>
          <h3>結局、いくら使った？</h3>
          <p>「精算」の隣の<strong>「個人」</strong>をタップ。田中さんが使ったのは唐揚げ1,200円とポテト300円で、合計<strong>1,500円</strong>。あと払う300円とは別の数字です。</p>
          <figure class="shot personal">
            <img src="/guide/personal.png" width="716" height="446" alt="「個人」を開くと田中、鈴木の利用額がそれぞれ1,500円と表示される">
          </figure>
        </section>

        <section>
          <h3>間違えたら「•••」で取り消し</h3>
          <p>「精算」に戻り、間違えて支払い済みにした金額の右の<strong>「•••」</strong>をタップします。</p>
          <figure class="shot strip more">
            <img src="/guide/more.png" width="668" height="118" alt="支払い済みの1,200円の右端にある三点ボタン">
          </figure>
          <p>相手・金額・日時を確認して<strong>「取り消す」</strong>を押すと、その支払いの記録が取り消され、未払い額が計算し直されます。</p>
          <figure class="shot popup undo">
            <img src="/guide/undo.png" width="580" height="336" alt="完了を取り消す確認画面。日時を確認し、右下の「取り消す」を押す">
          </figure>
          <p class="aside">昨晩の発言は取り消せません。</p>
        </section>

        <aside>
          <h3>既知の不具合</h3>
          <p>「今日は俺のおごりや！」と言った人が、翌朝いちばんにグループを作成することがあります。</p>
        </aside>
        <button type="button" class="close" @click="closeNotes">リリースノートを閉じる</button>
      </article>
    </details>
  </footer>
</template>

<style scoped>
.release { max-width: 26rem; margin: 0 auto 24px; --accent: #a3480b }
summary, .close {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 44px;
  color: #626c79;
  font-size: 12px;
  font-weight: 500;
  cursor: pointer;
}
summary { list-style: none }
summary::-webkit-details-marker { display: none }
.close { margin: 10px auto 0; background: transparent }
summary::after, .close::after {
  content: "";
  width: 5px;
  height: 5px;
  border: solid currentColor;
  border-width: 0 1px 1px 0;
  transform: translateY(-1px) rotate(45deg);
}
.release[open] summary::after, .close::after { transform: translateY(2px) rotate(225deg) }
article { counter-reset: step; font-size: 14px; line-height: 1.8; line-break: strict }
header, section, aside { padding: 22px 4px; border-top: 1px dashed #dad6d1 }
.edition { display: flex; align-items: center; gap: 6px; font-size: 15px; font-weight: 800 }
.edition::before { content: ""; width: 15px; height: 15px; border-radius: 5px; background: var(--primary) }
.edition span { font-size: 12px; color: var(--accent) }
h2 { font-size: 21px; line-height: 1.45; margin: 10px 0 0; letter-spacing: -.02em }
h3 { font-size: 16px; line-height: 1.55; margin: 0 }
section h3 { display: flex; align-items: baseline; gap: 9px; counter-increment: step }
section h3::before { content: counter(step, decimal-leading-zero); color: var(--accent); font-size: 13px }
p { color: #455061; margin: 9px 0 0 }
strong { color: var(--fg) }
.key, .aside, small { font-size: 13px; color: #626c79 }
.key { display: flex; align-items: center; gap: 7px; margin-top: 16px }
.key::before { content: ""; flex: none; width: 15px; height: 10px; border: 2px solid var(--primary); border-radius: 5px }
.shot { position: relative; margin: 14px auto 0; max-width: 358px }
.shot img { display: block; width: 100%; height: auto; border-radius: 14px; box-shadow: 0 0 0 1px #e6e8eb, 0 3px 10px #15264009 }
.shot + p { margin-top: 14px }
.popup { max-width: 290px }
.popup img { border-radius: 7% / 14% }
.strip { max-width: 334px; width: 94% }
.strip img { border-radius: 0; box-shadow: none }
.strip::before { content: ""; position: absolute; inset: -2px -3%; border-radius: 10px; border: 1px solid #e6e8eb }
/* 画像の比率に合わせて、操作する場所にだけ枠を重ねる */
.shot::after { content: ""; position: absolute; inset: var(--target); display: var(--highlight, none); border: 2px solid var(--primary); border-radius: 10px; pointer-events: none }
.payment, .popup, .expense, .copy, .personal, .more { --highlight: block }
.payment { --target: 40% 55% 40% 26%; }
.confirm { --target: 70% 8% 4% 58% }
.undo { --target: 74% 5% 3% 55% }
.expense { --target: 77% 2.5% 3.5%; }
.expense::after { border-radius: 17px; border-color: #aa4b08 }
.copy { --target: 10% -1.6% 10% 65% }
.personal { --target: 5% 71% 76% 15% }
.more { --target: 15% -1.5% 15% 89% }
.message { margin-top: 14px; border-radius: 12px; padding: 10px 16px; background: #f4f6f8; font-size: 15px; font-weight: 600 }
small { display: block; font-weight: 400; margin-bottom: 4px }
aside { border-bottom: 1px dashed #dad6d1 }
aside h3 { color: var(--accent); font-size: 14px }
</style>
