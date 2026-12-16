/* Caderno Macro Brasil — sumário, exportação em PDF (inteiro ou por seções) e tema. */
(function () {
  'use strict';

  function slug(s) {
    return s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
  }

  // 1. Agrupa cada h2 e o que vem depois em <section class="sec">
  function sectionize(prose) {
    var nodes = Array.prototype.slice.call(prose.childNodes);
    var current = document.createElement('section');
    current.className = 'sec';
    current.dataset.title = 'Abertura';
    var sections = [current];
    nodes.forEach(function (n) {
      if (n.nodeType === 1 && n.tagName === 'H2') {
        current = document.createElement('section');
        current.className = 'sec';
        current.dataset.title = n.textContent.trim();
        current.id = 'sec-' + (n.id || slug(n.textContent));
        sections.push(current);
      }
      current.appendChild(n);
    });
    prose.innerHTML = '';
    sections.forEach(function (s) { if (s.textContent.trim() || s.querySelector('figure')) prose.appendChild(s); });
    return Array.prototype.slice.call(prose.querySelectorAll(':scope > .sec'));
  }

  function setup() {
    var prose = document.querySelector('.doc .prose');
    if (!prose) return;
    var sections = sectionize(prose);

    // botões "exportar só esta seção" e texto do h2
    sections.forEach(function (sec) {
      var h2 = sec.querySelector('h2');
      if (!h2) return;
      var span = document.createElement('span');
      span.className = 'h2-text';
      while (h2.firstChild) span.appendChild(h2.firstChild);
      h2.appendChild(span);
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'btn btn--ghost no-print';
      b.textContent = 'PDF desta seção';
      b.addEventListener('click', function () { printSelected([sec], false); });
      h2.appendChild(b);
    });

    // sumário lateral
    var toc = document.querySelector('.toc__list');
    if (toc) {
      sections.forEach(function (sec) {
        if (!sec.querySelector('h2')) return;
        var li = document.createElement('li');
        var a = document.createElement('a');
        a.href = '#' + sec.id;
        a.textContent = sec.dataset.title;
        li.appendChild(a);
        toc.appendChild(li);
      });
      var links = toc.querySelectorAll('a');
      if ('IntersectionObserver' in window) {
        var io = new IntersectionObserver(function (entries) {
          entries.forEach(function (e) {
            if (!e.isIntersecting) return;
            links.forEach(function (l) { l.classList.toggle('is-active', l.getAttribute('href') === '#' + e.target.id); });
          });
        }, { rootMargin: '-20% 0px -70% 0px' });
        sections.forEach(function (s) { if (s.id) io.observe(s); });
      }
    }

    // botões do cabeçalho
    document.querySelectorAll('[data-export="all"]').forEach(function (b) {
      b.addEventListener('click', function () { doPrint(); });
    });
    var dlg = document.getElementById('picker');
    document.querySelectorAll('[data-export="pick"]').forEach(function (b) {
      b.addEventListener('click', function () {
        var list = dlg.querySelector('.picker__list');
        list.innerHTML = '';
        if (document.querySelector('.figures')) list.appendChild(option('__figuras', 'Números-chave', true));
        sections.forEach(function (sec, i) { list.appendChild(option(String(i), sec.dataset.title, true)); });
        if (dlg.showModal) dlg.showModal(); else doPrint();
      });
    });
    if (dlg) {
      dlg.addEventListener('close', function () {
        if (dlg.returnValue !== 'ok') return;
        var picked = [], figs = false;
        dlg.querySelectorAll('input:checked').forEach(function (c) {
          if (c.value === '__figuras') figs = true; else picked.push(sections[+c.value]);
        });
        if (picked.length) printSelected(picked, figs);
      });
    }
  }

  function option(value, label, checked) {
    var l = document.createElement('label');
    var c = document.createElement('input');
    c.type = 'checkbox'; c.value = value; c.checked = checked;
    l.appendChild(c);
    l.appendChild(document.createTextNode(label));
    return l;
  }

  function printSelected(secs, keepFigures) {
    document.body.classList.add('print-selected');
    secs.forEach(function (s) { s.classList.add('is-selected'); });
    var figs = document.querySelector('.figures');
    if (figs && !keepFigures) figs.classList.add('is-hidden');
    doPrint(function () {
      document.body.classList.remove('print-selected');
      document.querySelectorAll('.sec.is-selected').forEach(function (s) { s.classList.remove('is-selected'); });
      if (figs) figs.classList.remove('is-hidden');
    });
  }

  // abre <details> fechados para que as respostas saiam no PDF
  var reopened = [];
  window.addEventListener('beforeprint', function () {
    var d = document.querySelector('.print-date');
    if (d) d.textContent = new Date().toLocaleDateString('pt-BR');
    document.querySelectorAll('.quiz details:not([open])').forEach(function (x) { x.open = true; reopened.push(x); });
  });
  window.addEventListener('afterprint', function () {
    reopened.forEach(function (x) { x.open = false; });
    reopened = [];
  });

  function doPrint(after) {
    var title = document.title;
    var doc = document.querySelector('.doc');
    if (doc) document.title = (doc.dataset.docTitle || title) + ' — Caderno Macro Brasil';
    var done = function () {
      document.title = title;
      if (after) after();
      window.removeEventListener('afterprint', done);
    };
    window.addEventListener('afterprint', done);
    window.print();
  }

  // tema claro/escuro
  function theme() {
    var btn = document.querySelector('.theme-toggle');
    if (!btn) return;
    btn.addEventListener('click', function () {
      var root = document.documentElement;
      var cur = root.getAttribute('data-theme') ||
        (window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
      var next = cur === 'dark' ? 'light' : 'dark';
      root.setAttribute('data-theme', next);
      localStorage.setItem('cm-theme', next);
    });
  }

  function init() { setup(); theme(); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
