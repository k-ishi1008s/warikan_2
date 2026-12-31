<script setup>
import { ref } from 'vue'
import { WALIGA_URL } from '../settlement'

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
          <h2>先に帰ったのに、<br>締めのラーメン代が来た。</h2>
          <p>家で歯を磨いてたはずの人が、計算上は替え玉までしてる。そんな夜のために、<strong>途中精算</strong>ができるようになりました。</p>
          <p>先に払った人をまとめて記録すると、次の割り勘から自動で外れます。あとで入力漏れが見つかっても、その分だけ足せます。</p>
          <p class="key">画像のオレンジの枠がタップする場所です。</p>
        </header>

        <section>
          <h3>「先に帰るわ」が聞こえたら</h3>
          <p>今夜は4人で忘年会。鈴木さんが立て替えた4,800円を割ると、1人1,200円です。</p>
          <p><strong>「精算」</strong>を開くと、矢印の左が払う人、右が受け取る人。先に帰る田中さんと佐藤さんが鈴木さんに1,200円ずつ渡したら、下の<strong>「途中精算する」</strong>をタップ。</p>
          <figure class="shot payment">
            <img src="/guide/payment.png" width="716" height="718" alt="田中、佐藤、山田から鈴木へ各1,200円。合計の下に「途中精算する」ボタン">
          </figure>
          <p class="aside">waligaが動かせるのは数字までです。お金は各自で動かしてください。</p>
        </section>

        <section>
          <h3>払った2人をまとめてチェック</h3>
          <p>一覧には支払う人だけが出ます。<strong>田中さんと佐藤さん</strong>にチェックを入れ、金額を確認して<strong>「決定（2人）」</strong>をタップ。1人だけでも使えます。</p>
          <figure class="shot confirm">
            <img src="/guide/confirm.png" width="780" height="730" alt="途中精算する人の一覧で田中と佐藤を選択。山田は未選択。下の「決定（2人）」で確定する">
          </figure>
          <p>2人の金額に<strong>「完了」</strong>のスタンプが付きました。まだ払っていない山田さんは上に残ります。</p>
          <figure class="shot">
            <img src="/guide/paid.png" width="716" height="718" alt="山田の1,200円は未払い。佐藤と田中の1,200円には完了スタンプ">
          </figure>
          <p>次の立て替えでは、残った鈴木さんと山田さんだけが選ばれます。これで、安心して替え玉できます。</p>
          <figure class="shot defaults">
            <img src="/guide/defaults.png" width="464" height="82" alt="鈴木と山田だけがオレンジ色で選択され、田中と佐藤は未選択">
          </figure>
        </section>

        <section>
          <h3>帰った人を、今回だけ入れる</h3>
          <p>ここで鈴木さんのポケットから、忘れていたポテトのレシートが出てきました。900円。食べたのは鈴木さん、山田さん、そして電車の中の田中さんです。</p>
          <p>立て替えた人を鈴木さんにして、<strong>田中さんの名前をタップ</strong>。3人が選ばれたら、ポテト代900円を入力して<strong>「登録する」</strong>を押します。</p>
          <figure class="shot expense">
            <img src="/guide/expense.png" width="716" height="530" alt="鈴木が立て替えたポテト代900円。鈴木、田中、山田の3人が選択されている">
          </figure>
          <p>田中さんの名前が2回出てきます。下の1,200円は完了のまま。上の<strong>300円だけ</strong>が新たな未払いです。次の立て替えでは、田中さんの選択はまた外れます。</p>
          <figure class="shot">
            <img src="/guide/difference.png" width="716" height="834" alt="山田は1,500円、田中は300円が未払い。佐藤と田中の精算済みの1,200円はそのまま">
          </figure>
          <p class="aside">「一本しか食べてへん」は、引き続き当事者間での解決をお願いします。</p>
        </section>

        <section>
          <h3>LINEには未払い分だけ</h3>
          <p>「精算」の右上で<strong>「未払いをコピー」</strong>をタップ。「コピー済み」に変わったら、グループに貼り付けます。完了した分は入りません。</p>
          <figure class="shot strip copy">
            <img src="/guide/copy.png" width="668" height="90" alt="精算タブの右上にある「未払いをコピー」ボタン">
          </figure>
          <div class="message">
            <small>貼り付けるとこうなります</small>
            【忘年会｜精算】<br>山田 → 鈴木　¥1,500<br>田中 → 鈴木　¥300<br><br>{{ WALIGA_URL }}
          </div>
          <p class="aside">「急がんでええよ〜」の「〜」の数は口座残高とご相談ください。</p>
        </section>

        <section>
          <h3>結局、いくら使った？</h3>
          <p><strong>「個人」</strong>をタップすると、各自が負担した総額がわかります。田中さんは一次会の1,200円とポテトの300円で<strong>1,500円</strong>。このうち、まだ払っていないのが300円です。</p>
          <figure class="shot personal">
            <img src="/guide/personal.png" width="716" height="610" alt="個人タブでは鈴木、田中、山田が各1,500円、佐藤が1,200円">
          </figure>
          <p>「精算」の下にある「1人」は、合計を全員で割った目安です。食べた人が違うときは「個人」を見てください。</p>
        </section>

        <section>
          <h3>間違えて「完了」にしたら</h3>
          <p>たとえば、佐藤さんの分を間違えて記録したとき。「精算」に戻って、佐藤さんの金額の右にある<strong>「•••」</strong>をタップします。</p>
          <figure class="shot strip more">
            <img src="/guide/more.png" width="668" height="118" alt="佐藤から鈴木への1,200円の右端にある三点ボタン">
          </figure>
          <p>名前・金額・日時を確かめて<strong>「取り消す」</strong>をタップ。その支払いだけが未払いに戻り、次の立て替えから佐藤さんも自動で選ばれます。田中さんの完了はそのままです。</p>
          <figure class="shot popup undo">
            <img src="/guide/undo.png" width="580" height="380" alt="佐藤から鈴木への1,200円の完了を取り消す確認画面。右下に「取り消す」ボタン">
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
.defaults { max-width: 232px }
.defaults img { border-radius: 9px; box-shadow: none }
.confirm img { border-radius: 5.7% 5.7% 12px 12px }
.payment, .confirm, .undo, .expense, .copy, .personal, .more { --highlight: block }
.payment { --target: 83.4% 2.3% 2.4% }
.confirm { --target: 82.5% 3.6% 3.3% 35.6% }
.payment::after, .confirm::after, .expense::after { border-radius: 17px }
.undo { --target: 77% 5% 3% 55% }
.expense { --target: 77% 2.5% 3.5% }
.expense::after { border-color: #aa4b08 }
.copy { --target: 10% -1.6% 10% 65% }
.personal { --target: 3.4% 71% 83% 15% }
.more { --target: 15% -1.5% 15% 89% }
.message { margin-top: 14px; border-radius: 12px; padding: 10px 16px; background: #f4f6f8; font-size: 15px; font-weight: 600 }
small { display: block; font-weight: 400; margin-bottom: 4px }
aside { border-bottom: 1px dashed #dad6d1 }
aside h3 { color: var(--accent); font-size: 14px }
</style>
