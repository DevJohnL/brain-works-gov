window.BWG_FORMAT = (function () {
  function brl(value, opts) {
    opts = opts || {};
    if (value === null || value === undefined) return "não informado";
    var num = Number(value);
    var abbreviate = opts.abbreviate !== false;
    if (abbreviate) {
      var abs = Math.abs(num);
      if (abs >= 1e9) {
        return "R$" + (num / 1e9).toLocaleString("pt-BR", { minimumFractionDigits: 1, maximumFractionDigits: 1 }) + "B";
      }
      if (abs >= 1e6) {
        return "R$" + (num / 1e6).toLocaleString("pt-BR", { minimumFractionDigits: 1, maximumFractionDigits: 1 }) + "M";
      }
    }
    return num.toLocaleString("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 });
  }

  return { brl: brl };
})();
