/* Caderno Macro Brasil — gráficos em SVG puro, sem dependências.
   Uso no Markdown:  <figure class="chart" data-series="selic"></figure>
   Os dados vêm de _data/series.json (window.SERIES). Cada série:
   {
     "title": "...", "sub": "...", "unit": "%", "decimals": 2,
     "type": "line" | "step" | "bars",
     "x": "time" | "cat",
     "yMin": 0, "yMax": 16,                      (opcionais)
     "band": {"lo": 1.5, "hi": 4.5, "label": "Intervalo da meta"},  (opcional)
     "refs": [{"y": 3, "label": "Meta 3%"}],      (opcional)
     "series": [{"name": "Selic", "data": [["2026-01", 15], ...]}],
     "source": "BCB/SGS 432", "sourceUrl": "https://..."
   }
*/
(function () {
  'use strict';
  var NS = 'http://www.w3.org/2000/svg';
  var MESES = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

  function el(name, attrs, parent) {
    var n = document.createElementNS(NS, name);
    for (var k in attrs) n.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(n);
    return n;
  }
  function fmt(v, d) {
    return v.toLocaleString('pt-BR', { minimumFractionDigits: d, maximumFractionDigits: d });
  }
  function parseX(x) {
    // "2026-09" ou "2026-09-16"
    var p = String(x).split('-');
    return new Date(+p[0], (+p[1] || 1) - 1, +p[2] || 1).getTime();
  }
  function labelX(x, kind) {
    if (kind !== 'time') return String(x);
    var p = String(x).split('-');
    var s = MESES[(+p[1] || 1) - 1] + '/' + p[0].slice(2);
    return p[2] ? (+p[2]) + ' ' + s : s;
  }
  function niceTicks(min, max, n) {
    var span = max - min || 1;
    var step = Math.pow(10, Math.floor(Math.log10(span / n)));
    var err = (n * step) / span;
    if (err <= 0.15) step *= 10; else if (err <= 0.35) step *= 5; else if (err <= 0.75) step *= 2;
    var lo = Math.floor(min / step) * step, hi = Math.ceil(max / step) * step;
    var out = [];
    for (var v = lo; v <= hi + step / 2; v += step) out.push(+v.toFixed(10));
    return out;
  }

  function render(fig, cfg) {
    var d = cfg.decimals == null ? 2 : cfg.decimals;
    var unit = cfg.unit || '';
    var kind = cfg.x || 'time';
    var W = 680, H = cfg.height || 300, m = { t: 14, r: 64, b: 30, l: 44 };
    var iw = W - m.l - m.r, ih = H - m.t - m.b;

    // cabeçalho
    fig.innerHTML = '';
    var cap = document.createElement('figcaption');
    cap.innerHTML = '<p class="chart__title"></p><p class="chart__sub"></p>';
    cap.querySelector('.chart__title').textContent = cfg.title || '';
    cap.querySelector('.chart__sub').textContent = cfg.sub || '';
    fig.appendChild(cap);

    var multi = cfg.series.length > 1 || cfg.band;
    if (multi) {
      var lg = document.createElement('div');
      lg.className = 'chart__legend';
      cfg.series.forEach(function (s, i) {
        var sp = document.createElement('span');
        sp.innerHTML = '<i style="background:var(--series-' + (i + 1) + ')"></i>';
        sp.appendChild(document.createTextNode(s.name));
        lg.appendChild(sp);
      });
      if (cfg.band) {
        var sb = document.createElement('span');
        sb.innerHTML = '<i class="band"></i>';
        sb.appendChild(document.createTextNode(cfg.band.label || 'Intervalo'));
        lg.appendChild(sb);
      }
      fig.appendChild(lg);
    }

    // escalas
    var allX = [], allY = [];
    cfg.series.forEach(function (s) { s.data.forEach(function (p) { allX.push(p[0]); allY.push(p[1]); }); });
    if (cfg.band) allY.push(cfg.band.lo, cfg.band.hi);
    (cfg.refs || []).forEach(function (r) { allY.push(r.y); });
    var cats = [];
    if (kind === 'cat') allX.forEach(function (x) { if (cats.indexOf(x) < 0) cats.push(x); });
    var xs = kind === 'time' ? allX.map(parseX) : null;
    var xmin = kind === 'time' ? Math.min.apply(null, xs) : 0;
    var xmax = kind === 'time' ? Math.max.apply(null, xs) : cats.length - 1;
    var ymin = cfg.yMin != null ? cfg.yMin : Math.min.apply(null, allY);
    var ymax = cfg.yMax != null ? cfg.yMax : Math.max.apply(null, allY);
    var pad = (ymax - ymin) * 0.08;
    if (cfg.yMin == null) ymin -= pad;
    if (cfg.yMax == null) ymax += pad;
    var ticks = niceTicks(ymin, ymax, 5);
    ymin = Math.min(ymin, ticks[0]); ymax = Math.max(ymax, ticks[ticks.length - 1]);
    var bars = cfg.type === 'bars';
    function X(x) {
      if (kind === 'cat') {
        var i = cats.indexOf(x);
        if (bars) return m.l + (i + 0.5) * (iw / cats.length);
        return m.l + (cats.length === 1 ? iw / 2 : (i / (cats.length - 1)) * iw);
      }
      return m.l + ((parseX(x) - xmin) / (xmax - xmin || 1)) * iw;
    }
    function Y(y) { return m.t + ih - ((y - ymin) / (ymax - ymin)) * ih; }

    var svg = el('svg', { viewBox: '0 0 ' + W + ' ' + H, role: 'img', 'aria-label': (cfg.title || '') + '. ' + (cfg.sub || '') });
    var g = el('g', { class: 'grid' }, svg);
    var ax = el('g', { class: 'axis' }, svg);
    ticks.forEach(function (t) {
      if (t < ymin - 1e-9 || t > ymax + 1e-9) return;
      el('line', { x1: m.l, x2: m.l + iw, y1: Y(t), y2: Y(t) }, g);
      var tx = el('text', { x: m.l - 8, y: Y(t) + 4, 'text-anchor': 'end' }, ax);
      tx.textContent = fmt(t, t % 1 ? 1 : 0) + (unit === '%' ? '' : '');
    });
    // rótulos do eixo x
    var xlabels;
    if (kind === 'cat') xlabels = cats;
    else {
      // marcas de tempo regulares: janeiro de cada ano (ou trimestres se a janela for curta)
      xlabels = [];
      var y0 = new Date(xmin).getFullYear(), y1 = new Date(xmax).getFullYear();
      var years = y1 - y0;
      var stepY = years > 6 ? 2 : 1;
      if (years >= 2) {
        for (var yy = y0 + (new Date(xmin).getMonth() > 0 ? 1 : 0); yy <= y1; yy += stepY) xlabels.push({ x: yy + '-01', t: String(yy) });
      } else {
        for (var t = new Date(y0, 0, 1); t.getTime() <= xmax; t.setMonth(t.getMonth() + 3)) {
          if (t.getTime() < xmin) continue;
          xlabels.push({ x: t.getFullYear() + '-' + (t.getMonth() + 1), t: MESES[t.getMonth()] + '/' + String(t.getFullYear()).slice(2) });
        }
      }
    }
    xlabels.forEach(function (x, i) {
      var isObj = typeof x === 'object';
      var xv = isObj ? x.x : x;
      var anchor = kind === 'cat' && !bars ? (i === 0 ? 'start' : i === xlabels.length - 1 ? 'end' : 'middle') : 'middle';
      if (kind === 'time') {
        el('line', { x1: X(xv), x2: X(xv), y1: m.t + ih, y2: m.t + ih + 4, stroke: 'var(--ink-3)' }, ax);
        anchor = 'middle';
      }
      var tx = el('text', { x: X(xv), y: m.t + ih + 20, 'text-anchor': anchor }, ax);
      tx.textContent = isObj ? x.t : labelX(x, kind);
    });

    if (cfg.band) {
      el('rect', { class: 'band', x: m.l, width: iw, y: Y(cfg.band.hi), height: Y(cfg.band.lo) - Y(cfg.band.hi) }, svg);
    }
    (cfg.refs || []).forEach(function (r) {
      el('line', { class: 'refline', x1: m.l, x2: m.l + iw, y1: Y(r.y), y2: Y(r.y) }, svg);
      var t = el('text', { class: 'label', x: m.l + 4, y: Y(r.y) - 5 }, svg);
      t.textContent = r.label;
    });
    if (ymin <= 0 && ymax >= 0) el('line', { class: 'baseline', x1: m.l, x2: m.l + iw, y1: Y(0), y2: Y(0) }, svg);

    // marcas
    cfg.series.forEach(function (s, si) {
      var cls = 's' + (si + 1);
      if (bars) {
        var bw = Math.min(34, Math.max(6, (iw / cats.length) * 0.5 / cfg.series.length));
        s.data.forEach(function (p) {
          var x = X(p[0]) - (bw * cfg.series.length) / 2 + si * bw;
          var y0 = Y(Math.max(0, ymin)), y1 = Y(p[1]);
          var h = Math.abs(y0 - y1), top = Math.min(y0, y1);
          var r = Math.min(4, h / 2, bw / 2);
          // topo arredondado, base reta
          var up = p[1] >= 0;
          var path = up
            ? 'M' + x + ',' + (top + h) + 'V' + (top + r) + 'Q' + x + ',' + top + ' ' + (x + r) + ',' + top + 'H' + (x + bw - 2 - r) + 'Q' + (x + bw - 2) + ',' + top + ' ' + (x + bw - 2) + ',' + (top + r) + 'V' + (top + h) + 'Z'
            : 'M' + x + ',' + top + 'V' + (top + h - r) + 'Q' + x + ',' + (top + h) + ' ' + (x + r) + ',' + (top + h) + 'H' + (x + bw - 2 - r) + 'Q' + (x + bw - 2) + ',' + (top + h) + ' ' + (x + bw - 2) + ',' + (top + h - r) + 'V' + top + 'Z';
          el('path', { class: 'bar ' + cls, d: path }, svg);
          var vl = el('text', { class: 'label', x: x + (bw - 2) / 2, y: up ? top - 6 : top + h + 14, 'text-anchor': 'middle' }, svg);
          vl.textContent = fmt(p[1], d);
        });
        return;
      }
      var dstr = '';
      s.data.forEach(function (p, i) {
        var x = X(p[0]), y = Y(p[1]);
        if (i === 0) dstr += 'M' + x + ',' + y;
        else if (cfg.type === 'step') dstr += 'H' + x + 'V' + y;
        else dstr += 'L' + x + ',' + y;
      });
      el('path', { class: 'line ' + cls, d: dstr }, svg);
      if (kind === 'cat') s.data.forEach(function (p) { el('circle', { class: 'dot ' + cls, cx: X(p[0]), cy: Y(p[1]), r: 4 }, svg); });
      // rótulo direto no último ponto
      var last = s.data[s.data.length - 1];
      el('circle', { class: 'dot ' + cls, cx: X(last[0]), cy: Y(last[1]), r: 4 }, svg);
      var lt = el('text', { class: 'label-strong', x: X(last[0]) + 8, y: Y(last[1]) + 4 + (si === 1 && cfg.series.length > 1 ? 10 : 0) }, svg);
      lt.textContent = fmt(last[1], d) + (unit === '%' ? '%' : '');
    });

    fig.appendChild(svg);

    // camada de hover: mira + tooltip
    var tip = document.createElement('div');
    tip.className = 'chart__tip';
    fig.appendChild(tip);
    var cross = el('line', { class: 'cross', y1: m.t, y2: m.t + ih, x1: -10, x2: -10, opacity: 0 }, svg);
    var hit = el('rect', { x: m.l, y: m.t, width: iw, height: ih, fill: 'transparent' }, svg);
    var keys = (kind === 'cat' ? cats : cfg.series[0].data.map(function (p) { return p[0]; }));
    function move(ev) {
      var r = svg.getBoundingClientRect();
      var px = (ev.clientX - r.left) * (W / r.width);
      var best = 0, bd = Infinity;
      keys.forEach(function (k, i) { var dd = Math.abs(X(k) - px); if (dd < bd) { bd = dd; best = i; } });
      var key = keys[best];
      var html = '<b>' + labelX(key, kind) + '</b>';
      var ytop = Infinity;
      cfg.series.forEach(function (s) {
        var pt = s.data.filter(function (p) { return p[0] === key; })[0];
        if (!pt) return;
        ytop = Math.min(ytop, Y(pt[1]));
        html += '<br>' + s.name + ': ' + fmt(pt[1], d) + (unit === '%' ? '%' : unit ? ' ' + unit : '');
      });
      tip.innerHTML = html;
      cross.setAttribute('x1', X(key)); cross.setAttribute('x2', X(key)); cross.setAttribute('opacity', 1);
      var fr = fig.getBoundingClientRect();
      tip.style.left = (r.left - fr.left + X(key) * (r.width / W)) + 'px';
      tip.style.top = (r.top - fr.top + (ytop === Infinity ? m.t : ytop) * (r.height / H)) + 'px';
      tip.style.opacity = 1;
    }
    hit.addEventListener('pointermove', move);
    hit.addEventListener('pointerleave', function () { tip.style.opacity = 0; cross.setAttribute('opacity', 0); });

    // fonte + tabela de dados
    if (cfg.source) {
      var src = document.createElement('div');
      src.className = 'chart__src';
      src.innerHTML = 'Fonte: ';
      var a = document.createElement(cfg.sourceUrl ? 'a' : 'span');
      if (cfg.sourceUrl) a.href = cfg.sourceUrl;
      a.textContent = cfg.source;
      src.appendChild(a);
      fig.appendChild(src);
    }
    var det = document.createElement('details');
    det.className = 'chart__data';
    var sum = document.createElement('summary');
    sum.textContent = 'Ver dados em tabela';
    det.appendChild(sum);
    var tbl = document.createElement('table');
    var thead = '<thead><tr><th>' + (kind === 'cat' ? 'Vértice' : 'Data') + '</th>' + cfg.series.map(function (s) { return '<th>' + s.name + '</th>'; }).join('') + '</tr></thead>';
    var rows = keys.map(function (k) {
      return '<tr><td>' + labelX(k, kind) + '</td>' + cfg.series.map(function (s) {
        var pt = s.data.filter(function (p) { return p[0] === k; })[0];
        return '<td>' + (pt ? fmt(pt[1], d) : '–') + '</td>';
      }).join('') + '</tr>';
    }).join('');
    tbl.innerHTML = thead + '<tbody>' + rows + '</tbody>';
    det.appendChild(tbl);
    fig.appendChild(det);
  }

  function init() {
    var data = window.SERIES || {};
    document.querySelectorAll('figure.chart[data-series]').forEach(function (fig) {
      var cfg = data[fig.getAttribute('data-series')];
      if (!cfg) { fig.textContent = 'Série não encontrada: ' + fig.getAttribute('data-series'); return; }
      try { render(fig, cfg); } catch (e) { fig.textContent = 'Erro ao desenhar gráfico: ' + e.message; }
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
