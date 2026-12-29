// スクロールに合わせて、だるまにもう片方の目を入れる。
// JavaScript が使えないときと、動きを減らす設定のときは、両目の入った完成形のまま。
const page = document.getElementById('page');
const daruma = document.getElementById('daruma');
const eye = document.getElementById('eye');
const mark = document.getElementById('eye-mark');
const calm = matchMedia('(prefers-reduced-motion: reduce)');

function draw() {
  let p = 1;
  if (!calm.matches) {
    const box = daruma.getBoundingClientRect();
    const y = box.top + box.height * 0.43;
    const start = Math.min(innerHeight * 0.8, y + scrollY - 40);
    p = Math.max(0, Math.min(1, (start - y) / (innerHeight * 0.34)));
  }
  eye.setAttribute('r', 7.5 * p);
  mark.setAttribute('r', 5 * p);
  page.style.setProperty('--sun', 0.86 + 0.14 * p);
}

addEventListener('scroll', draw, { passive: true });
addEventListener('resize', draw);
addEventListener('load', draw);
calm.addEventListener('change', draw);
draw();
