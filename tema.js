// Modo claro / escuro da Central.
// Vale para a página inicial e todas as ferramentas. A escolha fica salva neste navegador.
(function () {
  var CHAVE = "central-tema";
  var raiz = document.documentElement;

  function lerTema() {
    try { return localStorage.getItem(CHAVE) === "escuro" ? "escuro" : "claro"; } catch (e) { return "claro"; }
  }
  function aplicar(tema) {
    raiz.setAttribute("data-tema", tema);
    var b = document.getElementById("botao-tema");
    if (b) {
      b.textContent = tema === "claro" ? "🌙" : "☀️";
      b.title = tema === "claro" ? "Mudar para o modo escuro" : "Mudar para o modo claro";
      b.setAttribute("aria-label", b.title);
    }
  }

  // Aplica já, antes de a página aparecer, para não piscar.
  aplicar(lerTema());

  document.addEventListener("DOMContentLoaded", function () {
    var b = document.createElement("button");
    b.id = "botao-tema";
    b.type = "button";
    b.addEventListener("click", function () {
      var novo = raiz.getAttribute("data-tema") === "claro" ? "escuro" : "claro";
      try { localStorage.setItem(CHAVE, novo); } catch (e) {}
      aplicar(novo);
    });
    document.body.appendChild(b);
    aplicar(raiz.getAttribute("data-tema"));
  });

  // Se mudar o tema em outra aba, acompanha.
  window.addEventListener("storage", function (e) { if (e.key === CHAVE) aplicar(lerTema()); });
})();
